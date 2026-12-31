function [I, u, M] = mpc_charging(Pc, cfg, M, x, soc_target, SOH_hat, Ta, dt)
%MPC_CHARGING  Sterowanie predykcyjne szybkim ładowaniem i temperaturą pakietu.
%
%   [I, u, M] = mpc_charging(Pc, cfg, M, x, soc_target, SOH_hat, Ta, dt)
%     Pc    model pakietu znany regulatorowi
%     M     pamięć regulatora, na początku sesji []
%     x     estymata stanu [Tc; Ts; SOC; V1]
%   Wynik: prąd pakietu I [A] i sterowanie termiczne u od -1 do 1.
%
%   Co Pc.mpc.Ts sekund regulator przewiduje przebieg na N kroków w przód
%   modelem pack_step i minimalizuje koszt wyrażony w minutach:
%       J = 2 suma Ts (SOC_cel - SOC_k)/(SOC_cel - SOC_0) - (minuty na SOC) SOC_N
%           + w_E E_term + w_Q dQ + kara za przekroczenia
%   Pierwszy składnik to czas ładowania, gdy sesja kończy się w horyzoncie,
%   drugi wycenia ładunek dostarczony, gdy trwa ona dłużej.
%   przy ograniczeniach: 0 <= I <= I_cap, -1 <= u <= 1, potencjał anody
%   phi >= phi_margin, V <= Vmax, Tc <= Tc_max, SOC <= soc_target.
%   Model nieliniowy jest linearyzowany wzdłuż poprzedniego rozwiązania.
%   W każdej próbce wykonuje się jedną iterację (Diehl i in. 2005), a zadanie
%   kwadratowe rozwiązuje qp_ipm. Między próbkami sterowanie jest stałe.
%   M.fresh = true oznacza, że sterowanie wyznaczono w tym kroku.
c = Pc.mpc;
if isempty(M)
    M.t = 0; M.Is = cfg.I_cap/2*ones(1, c.N); M.us = -0.5*(x(1) < Pc.T_precond)*ones(1, c.N);
    M.n_qp = 0; M.kkt = 0; M.t_cpu = 0; n_it = c.n_start;
elseif M.t >= c.Ts - 1e-9
    M.t = 0; n_it = 1;
    M.Is = M.Is([2:end end]); M.us = M.us([2:end end]);
else
    n_it = 0;
end
for it = 1:n_it
    t0 = tic;
    [M.Is, M.us, kkt] = sqp_step(Pc, cfg, c, x, M.Is, M.us, soc_target, SOH_hat, Ta);
    M.n_qp = M.n_qp + 1; M.kkt = max(M.kkt, kkt); M.t_cpu = max(M.t_cpu, toc(t0));
end
M.t = M.t + dt; M.fresh = n_it > 0;
I = M.Is(1); u = M.us(1);
end

function [Is, us, kkt] = sqp_step(P, cfg, c, x0, Is, us, soc_t, SOH, Ta)
N = c.N; nz = 3*N;                       % zmienne: dI/I_cap, du, odchyłka s
G = zeros(4, 2*N);                       % czułość stanu na sterowania
w_t = 2*c.Ts/60/max(soc_t - x0(3), 0.02);  % minuty na jednostkę brakującego SOC w kroku
g = zeros(nz, 1); A = zeros(4*N, nz); b = zeros(4*N, 1);
h = [1e-3 1e-3 1e-5 1e-5];
x = x0;
for k = 1:N
    [xn, o] = stage(P, c, x, Is(k), us(k), SOH, Ta);
    Fx = zeros(4); Ox = zeros(4);
    for j = 1:4
        xp = x; xp(j) = xp(j) + h(j);
        [f, q] = stage(P, c, xp, Is(k), us(k), SOH, Ta);
        Fx(:, j) = (f - xn)/h(j); Ox(:, j) = (q - o)/h(j);
    end
    [f1, q1] = stage(P, c, x, Is(k) + 1e-3*cfg.I_cap, us(k), SOH, Ta);
    du = 1e-3*(1 - 2*(us(k) > 0.5));     % różnica w głąb przedziału
    [f2, q2] = stage(P, c, x, Is(k), us(k) + du, SOH, Ta);
    Fw = [(f1 - xn)/1e-3, (f2 - xn)/du]; Ow = [(q1 - o)/1e-3, (q2 - o)/du];
    col = [k, N + k];
    Oz = Ox*G; Oz(:, col) = Oz(:, col) + Ow;
    G = Fx*G; G(:, col) = G(:, col) + Fw;
    g(1:2*N) = g(1:2*N) + (c.w_E*Oz(3, :) + c.w_Q*Oz(4, :) - w_t*G(3, :))';
    r = 4*(k - 1) + (1:4);
    % Ograniczenia kroku, skalowane: 10 mV anody, 10 mV ogniwa, 1 K, 1% SOC
    A(r, 1:2*N) = [-Oz(1, :)/0.01; Oz(2, :)/0.01; G(1, :); G(3, :)/0.01];
    A(r, 2*N + k) = -1;
    b(r) = [(o(1) - P.phi_margin)/0.01; (cfg.Vmax - o(2))/0.01; c.Tc_max - xn(1); (soc_t - xn(3))/0.01];
    x = xn;
end
min_per_soc = 60*P.Q_pack_Ah*SOH/cfg.I_cap;
g(1:2*N) = g(1:2*N) - min_per_soc*G(3, :)';
g(2*N+1:end) = c.w_slack;
H = blkdiag(c.prox*eye(2*N), 1e-3*eye(N));
i0 = Is'/cfg.I_cap; u0 = us'; e = eye(nz);
A = [A; e(1:2*N, :); -e];
b = [b; min(1 - i0, c.trust); min(1 - u0, c.trust); min(i0, c.trust); min(1 + u0, c.trust); zeros(N, 1)];
[z, info] = qp_ipm(H, g, A, b);
kkt = info.kkt;
Is = min(max(Is + cfg.I_cap*z(1:N)', 0), cfg.I_cap);
us = min(max(us + z(N+1:2*N)', -1), 1);
end

function [xn, o] = stage(P, c, x, I, u, SOH, Ta)
% Krok modelu i wyjścia: phi [V], V ogniwa [V], energia [kWh], utrata [ppm]
[xn, y] = pack_step(P, x, I, u, Ta, c.Ts, SOH);
s = aging_stress(P, 0.5*(x(1) + xn(1)), x(3), y(6), 0, c.Ts);
o = [y(5); y(1); y(4)*c.Ts/3.6e6; 1e6*(c.dQ_cal*s(1) + c.dQ_cyc*s(2))];
end
