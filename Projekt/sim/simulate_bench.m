function L = simulate_bench(P, D, ctrl, sc, U)
%SIMULATE_BENCH  Próba stanowiskowa regulatora chłodzenia dla N pakietów jednocześnie.
%
%   L = simulate_bench(P, D, ctrl, sc, U)
%     P     model nominalny znany regulatorowi
%     D     nastawy z design_regulators
%     ctrl  'PI', 'GS', 'GS_FF', 'LQI', 'HINF', 'SMC' albo 'MRAC'
%     sc    przebieg próby (bench_scenario)
%     U     parametry N rzeczywistych pakietów, wiersz to jeden pakiet:
%           [Gcs, Gcool, C, Gamb, R] względem nominalnych, stała czasowa
%           napędu chłodzenia [s] (dynamika nieznana regulatorowi), szum Ts [K]
%   Wyniki to macierze czas x pakiet: L.Tc, L.Ts, L.u, L.Tc_hat, dla MRAC
%   także L.eta (estymata sprawności chłodzenia) i L.Tc_m (model odniesienia).
%   Obiekt cieplny całkuje niejawna metoda Eulera, tak jak pack_step.
if nargin < 5 || isempty(U), U = [ones(1, 5), 0, 0]; end
dt = sc.dt; n = numel(sc.t); N = size(U, 1);
Gcs = P.Gcs*U(:, 1); Gco = P.Gcool*U(:, 2); Qmx = P.Qcool_max*U(:, 2);
Cc = P.Cc*U(:, 3); Cs = P.Cs*U(:, 3); Ga = P.Gamb*U(:, 4);
al = 1 - exp(-dt./max(U(:, 6), 1e-9));
rs = RandStream('mt19937ar', 'Seed', 24);
Tc = sc.T0*ones(N, 1); Ts = Tc; Th = Tc; z = zeros(N, 1); ua = z;
L = struct('Tc', zeros(n, N), 'Ts', zeros(n, N), 'u', zeros(n, N), 'Tc_hat', zeros(n, N));
mrac = strcmp(ctrl, 'MRAC');
if mrac
    xm = zeros(3, N); th = zeros(1, N); M = D.mrac; K = D.lqi.K;
    [L.eta, L.Tc_m] = deal(zeros(n, N));
end
Tr0 = sc.Tref(1);
for k = 1:n
    Tr = sc.Tref(k);
    Tsm = Ts + U(:, 7).*randn(rs, N, 1);
    Qh = sc.Q(k)*ones(N, 1);
    e = Th - Tr;
    switch ctrl
        case {'PI', 'GS', 'GS_FF'}
            [Kp, Ki] = gs_gains(P, Tsm, ~strcmp(ctrl, 'PI'));
            ur = Kp.*e + z + strcmp(ctrl, 'GS_FF')*P.ff_gain*Qh/P.Qcool_max;
            dz = Ki.*e;
        case 'LQI'
            ur = -(D.lqi.K(1)*e + D.lqi.K(2)*(Tsm - Tr) + D.lqi.K(3)*z); dz = e;
        case 'HINF'
            ur = -(D.hinf.K(1)*e + D.hinf.K(2)*(Tsm - Tr) + D.hinf.K(3)*z); dz = e;
        case 'SMC'
            ur = smc_controller(P, Tsm, Th, Qh, Tr, sc.Ta); dz = 0*e;
        case 'MRAC'
            x = [e'; (Tsm - Tr)'; z'];
            if Tr ~= Tr0, xm(1:2, :) = xm(1:2, :) + Tr0 - Tr; Tr0 = Tr; end
            ub = -K*x;
            ur = ((1 - th).*ub)'; dz = e;
        otherwise
            error('simulate_bench:ctrl', 'Nieznany regulator: %s', ctrl);
    end
    u = min(1, max(0, ur));
    sat = (ur >= 1 & e > 0) | (ur <= 0 & e < 0);
    if mrac
        xm(:, ur' >= 1 | ur' <= 0) = x(:, ur' >= 1 | ur' <= 0);   % w nasyceniu bez adaptacji
        th = min(M.th_max, max(M.th_min, th + dt*M.gam*ub.*(M.PB'*(x - xm))));
        % Model odniesienia: pakiet nominalny z LQI, znane straty i otoczenie
        um = min(1, max(0, -K*xm)); Tm = xm(1:2, :) + Tr;
        Qm = um.*min(P.Qcool_max, P.Gcool*max(Tm(2, :) - P.T_chill, 0));
        q = P.Gcs*(Tm(1, :) - Tm(2, :));
        xm = xm + dt*[(Qh' - q)/P.Cc; (q - P.Gamb*(Tm(2, :) - sc.Ta) - Qm)/P.Cs; xm(1, :)];
        L.eta(k, :) = 1./(1 - th); L.Tc_m(k, :) = xm(1, :) + Tr;
    end
    z = z + dt*dz.*~sat;
    % Obiekt: napęd chłodzenia i dwa węzły cieplne
    ua = ua + al.*(u - ua);
    g = sc.theta(k)*Gco; qm = sc.theta(k)*Qmx;
    lin = g.*(Ts - P.T_chill) < qm;
    on = ua > 0 & Ts > P.T_chill;
    Gk = g.*ua.*(lin & on); Qk = qm.*ua.*(~lin & on);
    a11 = Cc/dt + Gcs; a22 = Cs/dt + Gcs + Ga + Gk;
    b1 = Cc/dt.*Tc + sc.Q(k)*U(:, 5);
    b2 = Cs/dt.*Ts + Ga*sc.Ta + Gk*P.T_chill - Qk;
    dd = a11.*a22 - Gcs.^2;
    Tc = (a22.*b1 + Gcs.*b2)./dd; Ts = (Gcs.*b1 + a11.*b2)./dd;
    Th = core_observer(P, Th, Tsm, Qh, dt);
    L.Tc(k, :) = Tc'; L.Ts(k, :) = Ts'; L.u(k, :) = u'; L.Tc_hat(k, :) = Th';
end
end
