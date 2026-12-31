function ok = run_tests()
%RUN_TESTS  Testy poprawności modelu i regulatorów. Wynik każdego testu: [OK] albo [BŁĄD].
%
%   ok = run_tests() zwraca true, gdy wszystkie testy przeszły.
%   Testy sprawdzają fizykę modelu (bilans energii i ładunku), numerykę
%   (zbieżność względem kroku, stabilność metody niejawnej) i logikę regulatorów.
P = bms_params();
fprintf('\n=== Testy poprawności ===\n');
res = {};

%% T1: bilans energii w każdym kroku
[~, lg] = simulate_session(P, strategy_config(P, 'LIFE'), struct('Ta', 0, 'soc_plug', 0.2));
e = max(abs(lg.bal));
res(end+1,:) = {'T1 bilans energii, reszta w kroku poniżej 1e-6 J', e < 1e-6, sprintf('%.2e J', e)};

%% T2: bilans ładunku (całka prądu = zmiana SOC)
o = struct('Ta', 25, 'soc_plug', 0.2, 'drive_s', 0);
[~, lg] = simulate_session(P, strategy_config(P, 'GS_SAFE'), o);
dq = sum(lg.I)*1/3600/P.Q_pack_Ah;
dsoc = lg.soc(end) - 0.2;
res(end+1,:) = {'T2 bilans ładunku, całka prądu równa zmianie SOC', abs(dq - dsoc) < 1e-9, sprintf('%.2e', abs(dq - dsoc))};

%% T3: zbieżność względem kroku, dt = 1 s i 0,25 s
o1 = o; o1.dt = 1; o2 = o; o2.dt = 0.25;
r1 = simulate_session(P, strategy_config(P, 'GS_SAFE'), o1);
r2 = simulate_session(P, strategy_config(P, 'GS_SAFE'), o2);
d = abs(r1.Tc_max - r2.Tc_max);
res(end+1,:) = {'T3 zbieżność względem kroku, różnica Tc,max poniżej 0,05 K', d < 0.05, sprintf('%.3f K', d)};

%% T4: stabilność metody niejawnej przy dużym kroku (postój, dt = 600 s)
x = [40; 40; 0.5; 0]; Tlog = zeros(200, 1);
for k = 1:200
    x = pack_step(P, x, 0, 0, 10, 600, 1);
    Tlog(k) = x(1);
end
mono = all(diff(Tlog) <= 1e-12) && Tlog(end) > 10 - 1e-6;
res(end+1,:) = {'T4 stabilność przy kroku 600 s, monotoniczne stygnięcie', mono, sprintf('T_end = %.3f °C', Tlog(end))};

%% T5: napięcie nie przekracza Vmax (faza CV)
[~, lg] = simulate_session(P, strategy_config(P, 'STD_90'), struct('Ta', 25, 'soc_plug', 0.5, 'soc_target', 1.0, 'drive_s', 0));
vm = max(lg.V);
res(end+1,:) = {'T5 faza CV, napięcie ogniwa nie przekracza 4,202 V', vm <= P.V_max_cell + 0.002, sprintf('U_max = %.4f V', vm)};

%% T6: strategia LIFE nie dopuszcza litowania
worst = Inf;
for Ta = [-10 0 10 25]
    [r, ~] = simulate_session(P, strategy_config(P, 'LIFE'), struct('Ta', Ta, 'soc_plug', 0.2));
    worst = min(worst, r.phi_min_mV);
end
res(end+1,:) = {'T6 strategia LIFE, potencjał anody nieujemny od -10 do 25°C', worst >= 0, sprintf('phi_min = %.1f mV', worst)};

%% T7: GS równy PI w punkcie projektowym, k = 3 przy małym rho
[Kp1, Ki1] = gs_gains(P, P.T_chill + 17, true);
[Kp2, ~, k2] = gs_gains(P, P.T_chill + 2, true);
okgs = abs(Kp1 - P.Kp) < 1e-12 && abs(Ki1 - P.Ki) < 1e-15 && abs(k2 - 3) < 1e-12 && abs(Kp2 - 3*P.Kp) < 1e-12;
res(end+1,:) = {'T7 harmonogram GS, k(17 K) = 1 i k(2 K) = 3', okgs, ''};

%% T8: zbieżność obserwatora Tc (błąd początkowy 5 K)
st = init_state(30, 0.5, 1); st.Tc_hat = 25;
cfg = strategy_config(P, 'GS_SAFE');
seg = struct('mode', 2, 'P_drive', 0, 'soc_target', 0.8, 'charge_en', 0, 'precond', 0);
for k = 1:600
    st = bms_step(P, P, cfg, st, seg, 30, 1);
end
eo = abs(st.x(1) - st.Tc_hat);
res(end+1,:) = {'T8 obserwator, błąd estymacji Tc poniżej 0,1 K po 10 min', eo < 0.1, sprintf('%.4f K', eo)};

%% T9: monotoniczność modelu starzenia
s1 = aging_stress(P, 25, 0.5, 0, 0, 86400); s2 = aging_stress(P, 35, 0.5, 0, 0, 86400);
s3 = aging_stress(P, 25, 0.9, 0, 0, 86400);
c1 = aging_stress(P, 25, 0.5, 3.5, 0, 3600); c2 = aging_stress(P, 25, 0.5, 7, 0, 1800);
okm = s2(1) > s1(1) && s3(1) > s1(1) && c2(2) > c1(2);
gT = (s2(1)/s1(1))^P.z_cal; gV = (s3(1)/s1(1))^P.z_cal; gC = (c2(2)/c1(2))^P.z_cyc;
res(end+1,:) = {'T9 starzenie rośnie z temperaturą, SOC i prądem', okm, ...
    sprintf('utrata pojemności: 35°C %.2f, SOC 90%% %.2f, 2C %.2f raza', gT, gV, gC)};

%% T10: kalibracja, 9% po 10 latach przy 25°C i SOC 50%
A = aging_update(P, aging_init(), [3650*s1(1), 0, 0]);
res(end+1,:) = {'T10 kalibracja, starzenie kalendarzowe 9% po 10 latach w 25°C', abs(A.Q_cal - 0.09) < 1e-9, sprintf('%.4f', A.Q_cal)};

%% T11: powtarzalność symulacji 10-letniej (to samo ziarno)
P1 = P; P1.years = 1;
[~, i1] = simulate_lifetime(P1, 'LIFE_ADAPT', 'madryt', struct('seed', 3, 'years', 1));
[~, i2] = simulate_lifetime(P1, 'LIFE_ADAPT', 'madryt', struct('seed', 3, 'years', 1));
res(end+1,:) = {'T11 powtarzalność, to samo ziarno daje ten sam wynik', i1.SOH_10y == i2.SOH_10y, sprintf('SOH(1 rok) = %.5f', i1.SOH_10y)};

%% T12: parametry pakietu zgodne z wykładem
okp = abs(P.Q_pack_Ah - 175) < 1e-9 && abs(P.E_pack_kWh - 60.48) < 1e-9 && abs(P.Rn_pack - 0.05376) < 1e-12;
res(end+1,:) = {'T12 pakiet 96s50p, 175 Ah, 60,48 kWh, 53,76 mOhm', okp, ''};

%% T13: ostatni etap badania wkładu mechanizmów odtwarza strategię LIFE
L = strategy_config(P, 'LIFE');
q = struct('years', 1, 'mod', @(c) setfield(setfield(L, 'name', c.name), 'adaptive', 0));
[~, i1] = simulate_lifetime(P, 'STD_100', 'madryt', q);
[~, i2] = simulate_lifetime(P, 'LIFE', 'madryt', struct('years', 1));
res(end+1,:) = {'T13 złożenie mechanizmów daje strategię LIFE', i1.SOH_10y == i2.SOH_10y, sprintf('SOH(1 rok) = %.5f', i2.SOH_10y)};

%% T14: LIFE_PRO utrzymuje rdzeń poniżej 40°C przez cały rok w Dubaju
[~, i1] = simulate_lifetime(P, 'LIFE_PRO', 'dubaj', struct('years', 1));
res(end+1,:) = {'T14 LIFE-PRO w Dubaju, rdzeń w pracy poniżej 40°C', i1.Tc_max_active < P.T_lim, sprintf('Tc,max = %.1f °C', i1.Tc_max_active)};

%% T15: chłodzenie postojowe pobiera energię z baterii
st = init_state(40, 0.6, 1);
[st, rec] = bms_step(P, P, strategy_config(P, 'LIFE_PRO'), st, struct('mode', 4), 42, 60);
e = abs(-rec(1)*P.ns*ocv_nmc(P, 0.6) - rec(9))/rec(9);
res(end+1,:) = {'T15 energia chłodzenia postojowego pobrana z baterii', rec(1) < 0 && st.x(3) < 0.6 && e < 0.05, sprintf('różnica mocy %.1f%%', 100*e)};

%% T16: estymata sprawności chłodzenia po awarii
[r, ~] = simulate_fault(P, P, 'ADAPT', struct('theta', 0.4));
res(end+1,:) = {'T16 RLS, sprawność chłodzenia po awarii z błędem poniżej 0,05', abs(r.theta_hat - 0.4) < 0.05, sprintf('estymata %.3f, prawda 0.400', r.theta_hat)};

%% T17: układ adaptacyjny utrzymuje temperaturę mimo awarii
[r, ~] = simulate_fault(P, P, 'ADAPT', struct('theta', 0.1));
res(end+1,:) = {'T17 awaria 90% chłodzenia, ADAPT utrzymuje rdzeń do 36,5°C', r.Tc_max <= 36.5, sprintf('Tc,max = %.1f °C', r.Tc_max)};

%% T18: sprawny układ nie wywołuje alarmu i nie wydłuża ładowania
[r, ~] = simulate_fault(P, P, 'ADAPT', struct('theta', 1));
[q, ~] = simulate_fault(P, P, 'GS_SAFE', struct('theta', 1));
res(end+1,:) = {'T18 bez awarii brak alarmu i ten sam czas ładowania', isnan(r.t_detect_s) && r.t_min == q.t_min, sprintf('%.1f min', r.t_min)};

%% T19: starzenie kalendarzowe proporcjonalne do modelu Schmalstiega i in. (2014)
ratio = zeros(4, 3);
Tt = [5 25 35 45]; St = [0.3 0.5 0.9];
for i = 1:4
    for j = 1:3
        s = aging_stress(P, Tt(i), St(j), 0, 0, 3650*86400);
        Us = ocv_nmc(P, St(j));
        ratio(i, j) = P.k_cal*s(1)^P.z_cal/((7.543*Us - 23.75)*1e6*exp(-6976/(Tt(i) + 273.15))*3650^0.75);
    end
end
dr = max(ratio(:))/min(ratio(:)) - 1;
res(end+1,:) = {'T19 starzenie kalendarzowe proporcjonalne do Schmalstiega', dr < 0.01, sprintf('stosunek %.3f, rozrzut %.1e', mean(ratio(:)), dr)};

%% T20: pomiar pojemności nieobciążony, błąd czujnika prądu przenosi się wprost
rs = RandStream('mt19937ar', 'Seed', 20);
sn = P.sensor;
m0 = mean(arrayfun(@(k) capacity_estimator(P, 0.9, rs, sn), 1:400));
sn.bias_I = 0.02;
m2 = mean(arrayfun(@(k) capacity_estimator(P, 0.9, rs, sn), 1:400));
res(end+1,:) = {'T20 pomiar pojemności nieobciążony, błąd prądu 2% daje 2% SOH', abs(m0 - 0.9) < 0.002 && abs(m2/m0 - 1.02) < 0.002, ...
    sprintf('%.4f i %.4f', m0, m2)};

%% T21: rozkład temperatur modułów, średnia zero i rozpiętość równa przyrostowi temperatury cieczy
P4 = P; P4.n_mod = 4;
d = module_offsets(P4, 3000, 1);
okd = abs(mean(d)) < 1e-12 && abs((d(end) - d(1)) - 0.75*3000/P4.G_fluid) < 1e-12 && isequal(module_offsets(P4, 3000, -1), -d);
res(end+1,:) = {'T21 moduły, odchyłki o średniej zero i rozpiętości 3/4 przyrostu cieczy', okd, sprintf('%.3f K', d(end) - d(1))};

%% T22: pakiet z modułów bez gradientu i rozrzutu daje wynik modelu skupionego
P4.G_fluid = 1e12;
[~, i1] = simulate_lifetime(P4, 'LIFE_ADAPT', 'madryt', struct('years', 1));
[~, i2] = simulate_lifetime(P, 'LIFE_ADAPT', 'madryt', struct('years', 1));
e = abs(i1.SOH_10y - i2.SOH_10y);
res(end+1,:) = {'T22 4 moduły bez gradientu równe modelowi skupionemu', e < 1e-9, sprintf('różnica SOH %.1e', e)};

%% T23: zmiana kierunku przepływu zmniejsza różnicę temperatur modułów
P4 = P; P4.n_mod = 4;
o = struct('Ta', 35, 'soc_plug', 0.2, 'drive_s', 0);
[~, l0] = simulate_session(P4, strategy_config(P, 'LIFE'), o);
P4.flow_rev_s = 120;
[~, l1] = simulate_session(P4, strategy_config(P, 'LIFE'), o);
d0 = max(l0.Tc_hot - l0.Tc_cold); d1 = max(l1.Tc_hot - l1.Tc_cold);
res(end+1,:) = {'T23 rewersja przepływu co 120 s zmniejsza różnicę temperatur modułów', d1 < 0.5*d0, sprintf('%.2f K i %.2f K', d0, d1)};

%% T24: doby reprezentatywne zgodne z symulacją każdego dnia (1 rok, Dubaj)
[~, i1] = simulate_lifetime(P, 'LIFE_PRO', 'dubaj', struct('years', 1));
[~, i2] = simulate_lifetime(P, 'LIFE_PRO', 'dubaj', struct('years', 1, 'daily', true));
e = 100*abs(i1.SOH_10y - i2.SOH_10y);
res(end+1,:) = {'T24 metoda wieloskalowa, różnica SOH po roku poniżej 0,2 p.p.', e < 0.2, sprintf('%.3f p.p.', e)};

%% T25: klimat z norm odtwarza średnie miesięczne i roczne, sinusoida bez zmian
days = [31 28 31 30 31 30 31 31 30 31 30 31];
mid = cumsum(days) - days/2;
e = 0; ea = 0;
for c = {'opole', 'madryt', 'dubaj'}
    Cn = climate_profile(c{1}, 'normy');
    e = max(e, max(abs(climate_mean(Cn, mid) - Cn.normals.mean)));
    ea = max(ea, abs(Cn.T_mean - mean(Cn.normals.mean)));
end
Cs = climate_profile('opole');
es = abs(ambient_temp(Cs, 200, 9) - (Cs.T_mean - Cs.A_year*cos(2*pi*185/365) + Cs.A_day*cos(-pi/2)));
res(end+1,:) = {'T25 klimat z norm 1991-2020 w środkach miesięcy, sinusoida bez zmian', e < 1e-9 && ea < 1e-9 && es < 1e-9, ...
    sprintf('%.1e K', max([e ea es]))};

%% T26: GS utrzymuje pulsację odcięcia pętli chłodzenia od 5,7 do 17 K
w = logspace(-5, -1, 300);
wc = arrayfun(@(r) thermal_loop(P, r, 1, w).wc, [6 10 17]);
d = (max(wc) - min(wc))/mean(wc);
res(end+1,:) = {'T26 gain scheduling, ta sama pulsacja odcięcia dla rho 6, 10 i 17 K', d < 0.01, sprintf('rozrzut %.1e', d)};

%% T27: tablice starzenia modelu z bloków zgodne z aging_stress
sb = btms_blocks_params(25, 'LIFE', 1, 0);
rs = RandStream('mt19937ar', 'Seed', 27); e = 0;
for k = 1:200
    T = -20 + 70*rand(rs); soc = rand(rs); I = 4*P.Q_cell_Ah*rand(rs);
    a = aging_stress(P, T, soc, I, 0, 1);
    g1 = interp1(sb.T_bp, sb.gcal_T, T)*interp1(sb.soc_bp, sb.gcal_V, soc)/86400;
    g2 = I/3600/(2*P.Q_cell_Ah)*interp1(sb.T_bp, sb.gcyc_T, T)*interp1(sb.C_bp, sb.gC, I/P.Q_cell_Ah) ...
        *interp1(sb.soc_bp, sb.gS, soc);
    e = max([e, abs(g1/a(1) - 1), abs(g2/a(2) - 1)]);
end
res(end+1,:) = {'T27 tablice starzenia w btms_bloki, błąd interpolacji poniżej 0,5% (200 punktów)', e < 5e-3, ...
    sprintf('błąd względny %.1e', e)};

%% T28: front Pareto na przykładzie z rozwiązaniem znanym z góry
nd = pareto_front([1 2 3 2 4 1], [3 2 1 3 1 4]);
res(end+1,:) = {'T28 front Pareto: punkty niezdominowane 1, 2 i 3', isequal(nd(:)', logical([1 1 1 0 0 0])), ...
    mat2str(double(nd(:)'))};

%% T29: próba stanowiskowa i pack_step to ten sam model pakietu, także po awarii
D = design_regulators(P);
sc = struct('dt', 1, 'Ta', 25, 'T0', 30, 't', (1:900)', 'Q', 3000*ones(900, 1), 'Tref', 28*ones(900, 1), ...
    'theta', [ones(450, 1); 0.6*ones(450, 1)]);
L = simulate_bench(P, D, 'LQI', sc);
x = [30; 30; 0.3; 0]; e = 0;
for k = 1:900
    Pk = P; Pk.Gcool = sc.theta(k)*P.Gcool; Pk.Qcool_max = sc.theta(k)*P.Qcool_max;
    I = fzero(@(I) pack_loss(Pk, x, I) - sc.Q(k), [0 600], optimset('TolX', 1e-10));   % prąd o stratach 3 kW
    x = pack_step(Pk, x, I, L.u(k), 25, 1, 1);
    e = max(e, max(abs(x(1:2)' - [L.Tc(k), L.Ts(k)])));
end
res(end+1,:) = {'T29 próba stanowiskowa zgodna z pack_step, awaria chłodzenia w połowie', e < 1e-6, sprintf('%.1e K', e)};

%% T30: iteracja Riccatiego, przykład ze złotym podziałem i reszta równania DARE dla pakietu
[k1, x1] = riccati_dare(1, 1, 1, 1);
gr = (1 + sqrt(5))/2; d = D.lqi;
r = d.Q + d.Ad'*d.X*d.Ad - d.Ad'*d.X*d.Bd/(d.R + d.Bd'*d.X*d.Bd)*(d.Bd'*d.X*d.Ad) - d.X;
e = [abs(x1 - gr), abs(k1 - 1/gr), norm(r)/norm(d.X), max(abs(eig(d.Ad - d.Bd*d.K)))];
res(end+1,:) = {'T30 LQI: rozwiązanie DARE i stabilna pętla', all(e(1:3) < 1e-9) && e(4) < 1, ...
    sprintf('reszta %.1e, największy biegun %.4f', e(3), e(4))};

%% T31: H-nieskończoność, norma pętli nie większa niż gamma, stabilność na brzegach niepewności
h = D.hinf; Acl = D.A - D.B*h.K; Ccl = h.C1 - h.D12*h.K; g = 0;
for w = [0 logspace(-6, 2, 400)], g = max(g, norm(Ccl*((1i*w*eye(3) - Acl)\h.B1))); end
po = -inf;
for a = [-1 1]*D.W.r_gain
    for b = [-1 0 1]*D.W.r_Gcs*P.Gcs
        po = max(po, max(real(eig(D.A + b*[-1 1 0; 0 0 0; 0 0 0]/P.Cc + b*[0 0 0; 1 -1 0; 0 0 0]/P.Cs - (1 + a)*D.B*h.K))));
    end
end
res(end+1,:) = {'T31 H-nieskończoność: norma pętli do gamma = 1, wzmocnienie +-67% i Gcs +-20%', g <= h.gamma && po < 0, ...
    sprintf('norma %.3f', g)};

%% T32: MRAC, funkcja Lapunowa i estymata sprawności chłodzenia przed awarią i po niej
M = D.mrac; r = M.Am'*M.P + M.P*M.Am;
L = simulate_bench(P, D, 'MRAC', bench_scenario(0.6), [1 1 1 1 1 15 0]);
e = [abs(L.eta(7100) - 1), abs(L.eta(end) - 0.6)];
res(end+1,:) = {'T32 MRAC: P > 0, pochodna V ujemna, estymata sprawności 100% i 60%', ...
    min(eig(M.P)) > 0 && max(eig(r)) < 0 && all(e < 0.01), sprintf('%.3f i %.3f', L.eta(7100), L.eta(end))};

%% T33: cztery modele Simulink tylko ze standardowych bloków, model E09 jako próba kontrolna
[n1, z1] = slx_blocks({'btms_bloki', 'btms_regulatory', 'btms_10_lat', 'btms_estymator'}); [~, z2] = slx_blocks({'btms_life_simulink'});
res(end+1,:) = {'T33 modele z bloczków bez MATLAB Function i S-Function', z1 == 0 && z2 > 0 && n1 > 1000, ...
    sprintf('%d bloków, funkcji %d', n1, z1)};

%% T34: tablice obciążenia modelu btms_10_lat aktualne i zgodne z simulate_day
W = load(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'data', 'soh_tables.mat')); Lt = W.tab.LIFE_PRO_dubaj;
C = climate_profile('dubaj'); cfg = apply_lambda(P, strategy_config(P, 'LIFE_PRO'), 1); doy = 6.5*365/12;
st = simulate_day(P, P, cfg, init_state(ambient_temp(C, doy, 0, 0), cfg.soc_ac, 1), C, doy, false);
[~, D1] = simulate_day(P, P, cfg, st, C, doy, false); [~, D2] = simulate_day(P, P, cfg, st, C, doy, true);
S1 = (365/12 - P.dc_per_month)*D1.S + P.dc_per_month*D2.S;
e = max(abs(S1 - squeeze(Lt.S(7, end, end, :))'));
res(end+1,:) = {'T34 tablice pętli SOH zgodne z modelem doby i parametrami P', isequaln(W.P, P) && e < 1e-9, sprintf('%.1e', e)};

%% T35: filtr EKF-AR przy błędach czujników, rezystancji większej o 25% i starcie z błędem 15 p.p.
o = struct('r_scale', 1.25, 'sensor', struct('e_soc', -0.15, 'off_I', 2, 'gain_I', 0.005, 'p_out', 0.01));
L = simulate_estimation(P, o); w = L.t > 600;
e = [100*rms(L.soc_hat(w, 3) - L.soc(w)), abs(L.r(end) - 1.25), abs(L.b(end) - 2)];
res(end+1,:) = {'T35 EKF-AR: RMSE SOC do 0,5 p.p., rezystancja do 2%, przesunięcie do 0,4 A', all(e < [0.5 0.025 0.4]), ...
    sprintf('%.2f p.p., %.3f, %.2f A', e)};

%% T36: spójność filtru, błąd SOC w granicach 3 odchyleń z macierzy kowariancji
L = simulate_estimation(P, struct('sensor', struct('e_soc', 0.1, 'off_I', 1)));
e = 100*mean(abs(L.soc_hat(:, 3) - L.soc) < 3*L.sd);
res(end+1,:) = {'T36 EKF-AR: błąd SOC w granicach 3 sigma przez co najmniej 99% czasu', e >= 99, sprintf('%.1f%%', e)};

%% T37: solver QP, rozwiązanie znane analitycznie i warunki KKT dla losowych zadań
rs = RandStream('mt19937ar', 'Seed', 5); c = 3*randn(rs, 8, 1);
z = qp_ipm(eye(8), -c, [eye(8); -eye(8)], ones(16, 1)); e = max(abs(z - min(max(c, -1), 1))); g = 0;
for k = 1:30
    M = randn(rs, 12); [~, q] = qp_ipm(M'*M + 0.01*eye(12), randn(rs, 12, 1), randn(rs, 25, 12), 0.1 + rand(rs, 25, 1)); g = max(g, q.kkt);
end
res(end+1,:) = {'T37 solver QP: rzut na kostkę i reszta KKT', e < 1e-5 && g < 1e-6, sprintf('%.1e i %.1e', e, g)};

%% T38: MPC dotrzymuje ograniczeń i nie jest wolniejsze od LIFE o więcej niż 1 min
o = struct('Ta', -10, 'soc_plug', 0.2, 'drive_s', 0);
a = simulate_session(P, strategy_config(P, 'MPC'), o); b = simulate_session(P, strategy_config(P, 'LIFE'), o);
res(end+1,:) = {'T38 MPC w -10°C: anoda, temperatura, czas względem LIFE', ...
    a.done && a.phi_min_mV > 0 && a.Tc_max < P.mpc.Tc_max + 0.5 && abs(a.t_charge_min - b.t_charge_min) < 1, sprintf('%.1f i %.1f min', a.t_charge_min, b.t_charge_min)};

%% T39: rezystancja większa o 30%, limit nominalny zawodzi, odporny i adaptacyjny chronią anodę
Pt = P; Pt.R0_ref = 1.3*P.R0_ref; Pt.R1_ref = 1.3*P.R1_ref; Pt.R_an_ref = 1.3*P.R_an_ref; o.Ta = -5; o.sensor = struct('off_I', 1); e = zeros(1, 3);
s = {'LIFE', 'LIFE_ROB', 'LIFE_ADR'};
for k = 1:3, r = simulate_session(Pt, strategy_config(P, s{k}), o, P); e(k) = r.phi_min_mV; end
res(end+1,:) = {'T39 rezystancja +30%: LIFE poniżej 0 V, LIFE-ROB i LIFE-ADR powyżej', e(1) < 0 && all(e(2:3) > 0), sprintf('%.1f, %.1f, %.1f mV', e)};

%% T40: estymator na pomiarach NASA B0005
Z = nasa_soc_validation(P); q = Z.summary; e = q.rmse_mean_pp;
res(end+1,:) = {'T40 pomiary NASA B0005: EKF-AR dokładniejszy niż EKF i całkowanie prądu', e(3) < e(2) && e(2) < e(1) && e(3) < 3, sprintf('%.1f, %.1f, %.1f p.p.', e)};

ok = all(cell2mat(res(:,2)));
for k = 1:size(res, 1)
    if res{k,2}, tag = '[OK]  '; else, tag = '[BŁĄD]'; end
    fprintf('  %s %-74s %s\n', tag, res{k,1}, res{k,3});
end
fprintf('  Wynik: %d/%d testów zaliczonych\n', nnz(cell2mat(res(:,2))), size(res, 1));
T = cell2table(res, 'VariableNames', {'test','passed','value'});
save_csv(T, 'tests');
end

function [n, z] = slx_blocks(models)
% Liczba bloków i bloków z kodem w plikach slx (bez uruchamiania Simulinka)
n = 0; z = 0; root = fileparts(fileparts(mfilename('fullpath')));
for k = 1:numel(models)
    d = tempname; mkdir(d); cl = onCleanup(@() rmdir(d, 's'));
    unzip(fullfile(root, 'simulink', [models{k} '.slx']), d);
    F = [dir(fullfile(d, 'simulink', 'blockdiagram.xml')); dir(fullfile(d, 'simulink', 'systems', '*.xml'))];
    for i = 1:numel(F)
        t = regexp(fileread(fullfile(F(i).folder, F(i).name)), '<Block BlockType="([^"]+)"', 'tokens'); t = [t{:}];
        n = n + numel(t); z = z + nnz(ismember(t, {'S-Function', 'Fcn', 'MATLABFcn', 'MATLABSystem', 'M-S-Function'}));
    end
    clear cl
end
end

function q = pack_loss(P, x, I)
[~, y] = pack_step(P, x, I, 0, 25, 1, 1);
q = y(2);
end
