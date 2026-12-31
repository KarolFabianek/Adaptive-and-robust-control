function L = simulate_estimation(P, o)
%SIMULATE_ESTIMATION  Jazda, postój i szybkie ładowanie z trzema estymatorami SOC.
%
%   L = simulate_estimation(P, o), pola o (opcjonalne):
%     Ta       temperatura otoczenia [°C] (20)
%     soc0     SOC na początku jazdy (0,85)
%     r_scale  rezystancja rzeczywista względem modelu (1)
%     dOCV     błąd charakterystyki OCV [V] (0)
%     sensor   błędy czujników, pola jak w sensor_init
%     seed     ziarno profilu jazdy (1)
%     t_drive, t_rest  czas jazdy i postoju [s] (2700 i 600)
%   Pakiet liczy pack_step z rezystancją r_scale razy większą niż w modelu
%   estymatora. Wynik: L.t, L.I, L.V, L.Tc, L.soc oraz tablice z kolumnami
%   'CC', 'EKF', 'EKF_AR': L.soc_hat. Dla EKF_AR także L.b, L.r i L.sd oraz
%   pomiary L.I_m, L.V_m (na ogniwo) i temperatura z obserwatora L.Tc_hat.
d = struct('Ta', 20, 'soc0', 0.85, 'r_scale', 1, 'dOCV', 0, 'sensor', struct(), 'seed', 1, 't_drive', 2700, 't_rest', 600);
f = fieldnames(d);
for k = 1:numel(f)
    if ~isfield(o, f{k}), o.(f{k}) = d.(f{k}); end
end
Pt = P; Pt.R0_ref = o.r_scale*P.R0_ref; Pt.R1_ref = o.r_scale*P.R1_ref; Pt.ocv_v = P.ocv_v + o.dOCV;
rs = RandStream('mt19937ar', 'Seed', o.seed);
I = drive_profile(P, rs, o.t_drive);
n1 = o.t_drive + o.t_rest;
n = n1 + 3600;
ty = {'CC', 'EKF', 'EKF_AR'}; est = cell(1, 3);
for j = 1:3
    s = o.sensor; s.type = ty{j};
    est{j} = sensor_init(P, o.soc0, s);
end
x = [o.Ta; o.Ta; o.soc0; 0]; Tc_hat = o.Ta;
L.soc_hat = zeros(n, 3); L.b = zeros(n, 1); L.r = L.b; L.sd = L.b; L.t = (0:n-1)';
L.I = L.b; L.V = L.b; L.Tc = L.b; L.soc = L.b; L.I_m = L.b; L.V_m = L.b; L.Tc_hat = L.b;
for k = 1:n
    if k <= o.t_drive
        Ik = I(k);
    elseif k <= n1 || x(3) >= 0.8
        Ik = 0;
    else
        Ik = min(P.I_dc_max, 300 - 170*max(0, x(3) - 0.7)/0.1);
    end
    L.soc(k) = x(3); L.I(k) = Ik; L.Tc(k) = x(1);
    for j = 1:3, L.soc_hat(k, j) = est{j}.E.x(1); end
    L.b(k) = P.np*est{3}.E.x(3); L.r(k) = est{3}.E.x(4); L.sd(k) = sqrt(est{3}.E.C(1));
    [x, y] = pack_step(Pt, x, Ik, 0, o.Ta, 1, 1);
    L.V(k) = y(1);
    for j = 1:3, est{j} = sensor_step(P, est{j}, y(6), y(1), Tc_hat, 1, 1); end
    L.I_m(k) = est{3}.I_m; L.V_m(k) = est{3}.V_m; L.Tc_hat(k) = Tc_hat;
    Tc_hat = core_observer(P, Tc_hat, x(2), y(2), 1);
    if k > n1 && x(3) >= 0.8 && k > n1 + 120 && all(L.I(max(1, k-300):k) == 0), break, end
end
f = fieldnames(L);
for j = 1:numel(f), L.(f{j}) = L.(f{j})(1:k, :); end
L.n_drive = o.t_drive; L.n_plug = n1;
end

function I = drive_profile(P, rs, n)
% Prąd pakietu w jeździe miejskiej: przyspieszenia, jazda stała i odzysk energii
I = zeros(n, 1); k = 1;
while k <= n
    m = randi(rs, [5 45]);
    p = [-1.3 -0.35 0 0.6]; c = [0.25 0.70 0.85 1];
    I(k:min(n, k + m - 1)) = p(find(rand(rs) <= c, 1))*P.Q_pack_Ah*(0.6 + 0.8*rand(rs));
    k = k + m;
end
I = filter(0.4, [1 -0.6], I);
end
