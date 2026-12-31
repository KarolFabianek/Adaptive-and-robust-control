function run_all(opts)
%RUN_ALL  Uruchamia cały projekt: testy, eksperymenty E01 do E28 i podsumowanie.
%
if nargin < 1, opts = struct(); end
if ~isfield(opts, 'quick'), opts.quick = 0; end
if ~isfield(opts, 'simulink'), opts.simulink = 1; end
if ~isfield(opts, 'summary'), opts.summary = 0; end
root = bms_setup();
if opts.summary
    T = readtable(fullfile(root, 'results', 'tests.csv'));
    write_summary(root, all(T.passed));
    return
end
t_all = tic;
fprintf('Sterowanie ładowaniem i temperaturą baterii pojazdu elektrycznego z ograniczeniem starzenia\n');
fprintf('Folder projektu: %s\n', root);

t = tic; ok = run_tests(); czas('testy', t);
if ~ok
    warning('run_all:tests', 'Nie wszystkie testy zaliczone, szczegóły w results/tests.csv');
end

if opts.quick, N = 10; else, N = 50; end
make_diagrams();
t = tic; exp01_model_maps();          czas('E01', t);
t = tic; exp02_fast_charge();         czas('E02', t);
t = tic; exp03_gain_scheduling();     czas('E03', t);
t = tic; exp04_charge_temperature();  czas('E04', t);
t = tic; exp05_lifetime();            czas('E05', t);
t = tic; exp06_monte_carlo(N, 'madryt'); czas('E06', t);
t = tic; exp07_rls_identification();  czas('E07', t);
t = tic; exp08_nasa_validation();     czas('E08', t);
if opts.simulink
    if license('test', 'Simulink') && ~isempty(ver('simulink'))
        t = tic;
        try
            run_simulink_validation(0); czas('E09', t);
        catch err
            warning('run_all:simulink', 'E09 pominięty, Simulink nie uruchomił się: %s', err.message);
        end
        t = tic;
        try
            run_simulink_blocks(); czas('E22', t);
        catch err
            warning('run_all:simulink', 'E22 pominięty, Simulink nie uruchomił się: %s', err.message);
        end
        t = tic;
        try
            run_bench_blocks(); czas('E24, Simulink', t);
        catch err
            warning('run_all:simulink', 'Model regulatorów E24 pominięty, Simulink nie uruchomił się: %s', err.message);
        end
        t = tic;
        try
            run_soh_blocks(); czas('E25', t);
        catch err
            warning('run_all:simulink', 'E25 pominięty, Simulink nie uruchomił się: %s', err.message);
        end
        t = tic;
        try
            run_ekf_blocks(); czas('E26, Simulink', t);
        catch err
            warning('run_all:simulink', 'Model estymatora E26 pominięty, Simulink nie uruchomił się: %s', err.message);
        end
    else
        fprintf(2, 'Simulink nie jest zainstalowany, porównania E09, E22, E24, E25 i E26 pominięte.\n');
    end
end
t = tic; exp10_robust_stability();    czas('E10', t);
t = tic; exp11_parking_protection();  czas('E11', t);
t = tic; exp12_ablation();            czas('E12', t);
t = tic; exp13_service_life();        czas('E13', t);
t = tic; exp14_sensitivity();         czas('E14', t);
t = tic; exp15_fault_tolerance();     czas('E15', t);
t = tic; exp16_soh_estimation();      czas('E16', t);
t = tic; exp17_aging_literature();    czas('E17', t);
t = tic; exp18_module_uniformity();   czas('E18', t);
t = tic; exp19_multiscale_check();    czas('E19', t);
t = tic; exp20_climate_normals();     czas('E20', t);
t = tic; exp21_charging_benchmark();  czas('E21', t);
t = tic; exp23_charging_pareto();     czas('E23', t);
t = tic; exp24_regulator_methods();   czas('E24', t);
t = tic; exp26_state_estimation(2*N);  czas('E26', t);
t = tic; exp27_mpc_charging();        czas('E27', t);
t = tic; exp28_robust_anode_limit(4*N); czas('E28', t);
make_overview();
make_requirements();
write_summary(root, ok);
fprintf('\nGotowe w %.1f min. Podsumowanie: results/PODSUMOWANIE.md\n', toc(t_all)/60);
end

function write_summary(root, ok)
%WRITE_SUMMARY  Tabela najważniejszych wyników z plików results/*.csv.
read_result = @(n) readtable(fullfile(root, 'results', [n '.csv']), 'TextType', 'char');
fid = fopen(fullfile(root, 'results', 'PODSUMOWANIE.md'), 'w', 'n', 'UTF-8');
cleaner = onCleanup(@() fclose(fid));
fprintf(fid, '# Podsumowanie wyników (wygenerowane przez run_all.m, %s, MATLAB R%s)\n\n', ...
    char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), version('-release'));
fprintf(fid, 'Testy poprawności: %s\n\n', tern(ok, 'wszystkie zaliczone', 'wykryto błędy, szczegóły w tests.csv'));
fprintf(fid, '## E05. SOH po 10 latach [%%]\n\n| klimat | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |\n|---|---:|---:|---:|---:|---:|\n');
S = read_result('e05_lifetime_summary');
for kl = {'opole', 'madryt', 'dubaj'}
    v = cellfun(@(s) S.SOH_10y_pct(strcmp(S.climate, kl{1}) & strcmp(S.strategy, s)), ...
        {'STD_100', 'STD_90', 'LIFE', 'LIFE_ADAPT', 'LIFE_PRO'});
    fprintf(fid, '| %s | %.1f | %.1f | %.1f | %.1f | %.1f |\n', kl{1}, v);
end
fprintf(fid, '\n## Spełnienie wymagań (E05)\n\nWymagania: SOH co najmniej 80%% po 10 latach, rdzeń poniżej 40°C w pracy, brak litowania anody.\n\n');
fprintf(fid, '| klimat | strategia | SOH po 10 latach | Tc,max w pracy | litowanie | wszystkie wymagania |\n|---|---|---:|---:|---:|---|\n');
for k = 1:height(S)
    ok_all = S.SOH_10y_pct(k) >= 80 && S.Tc_max_operation_C(k) < 40 && S.loss_plating_pct(k) == 0;
    fprintf(fid, '| %s | %s | %.1f%% | %.1f °C | %.2f p.p. | %s |\n', S.climate{k}, strrep(S.strategy{k}, '_', '-'), ...
        S.SOH_10y_pct(k), S.Tc_max_operation_C(k), S.loss_plating_pct(k), tern(ok_all, 'tak', 'nie'));
end
fprintf(fid, '\n## E06. Monte Carlo, Madryt: odsetek pakietów z SOH co najmniej 80%%\n\n');
st = read_result('e06_monte_carlo_stats_madryt');
fprintf(fid, '| strategia | średnie SOH | odchylenie standardowe | minimum | spełnia wymaganie |\n|---|---:|---:|---:|---:|\n');
for k = 1:height(st)
    fprintf(fid, '| %s | %.1f%% | %.2f p.p. | %.1f%% | %.0f%% |\n', strrep(st.strategy{k}, '_', '-'), st.SOH_mean_pct(k), ...
        st.SOH_std_pp(k), st.SOH_min_pct(k), st.P_meet_80_pct(k));
end
fprintf(fid, '\n## E02. Szybkie ładowanie od 20 do 80%% SOC: czas [min] i Tc,max [°C]\n\n| strategia | 0°C | 25°C | 35°C |\n|---|---|---|---|\n');
E = read_result('e02_fast_charge');
for s = {'CC', 'PI', 'GS', 'GS_SAFE', 'STD_90', 'LIFE'}
    fprintf(fid, '| %s |', strrep(s{1}, '_', '-'));
    for Ta = [0 25 35]
        r = E(strcmp(E.strategy, s{1}) & E.Ta_C == Ta, :);
        fprintf(fid, ' %.1f min, %.1f °C |', r.t_charge_min, r.Tc_max_C);
    end
    fprintf(fid, '\n');
end
f9 = fullfile(root, 'results', 'e09_simulink_validation_0C.csv');
if exist(f9, 'file')
    V = readtable(f9);
    fprintf(fid, '\n## E09. Porównanie modelu Simulink ze skryptem MATLAB\n\nLiczba kroków: %d i %d, największa różnica Tc: %.2e K, największa różnica prądu: %.2e A\n', ...
        V.steps_simulink, V.steps_matlab, V.max_dTc_K, V.max_dI_A);
end
G = read_result('e10_common_lyapunov');
fprintf(fid, '\n## E10. Stabilność odporna pętli chłodzenia\n\n| regulator | wspólna funkcja Lapunowa | gwarantowany zanik [1/s] |\n|---|---|---:|\n');
for k = 1:height(G)
    fprintf(fid, '| %s | %s | %.2e |\n', G.controller{k}, tern(G.common_P_found(k) == 1, 'istnieje', 'nie znaleziono'), G.guaranteed_decay_1_s(k));
end
K = read_result('e11_parking_protection');
fprintf(fid, '\n## E11. Ochrona baterii na postoju\n\n| klimat | strategia | SOH po 10 latach | Tc,max w pracy | miesiące powyżej 40°C |\n|---|---|---:|---:|---:|\n');
for k = 1:height(K)
    fprintf(fid, '| %s | %s | %.1f%% | %.1f °C | %d |\n', K.climate{k}, strrep(K.strategy{k}, '_', '-'), K.SOH_10y_pct(k), K.Tc_max_operation_C(k), K.months_above_40C(k));
end
Z = read_result('e13_service_life');
fprintf(fid, '\n## E13. Czas do 80%% SOH [lata]\n\n| klimat | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |\n|---|---:|---:|---:|---:|---:|\n');
for kl = {'opole', 'madryt', 'dubaj'}
    z = Z(strcmp(Z.climate, kl{1}), :);
    tx = compose('%.1f', z.years_to_80pct); tx(z.beyond_horizon == 1) = {'ponad 25'};
    fprintf(fid, '| %s | %s |\n', kl{1}, strjoin(tx, ' | '));
end
F = read_result('e15_random_faults'); D = read_result('e15_diagnosis');
fprintf(fid, '\n## E15. Awaria chłodzenia, %d losowych przypadków\n\n| układ | średnia Tc,max | najwyższa Tc,max | powyżej 40°C | mediana czasu | najdłuższy czas |\n|---|---:|---:|---:|---:|---:|\n', D.N);
for k = 1:height(F)
    fprintf(fid, '| %s | %.1f °C | %.1f °C | %.0f%% | %.1f min | %.1f min |\n', strrep(F.controller{k}, '_', '-'), F.Tc_max_mean_C(k), F.Tc_max_worst_C(k), ...
        F.share_above_40C_pct(k), F.t_charge_median_min(k), F.t_charge_worst_min(k));
end
fprintf(fid, '\nWykryte awarie: %.0f%%, mediana czasu wykrycia: %.0f s, fałszywe alarmy w sprawnych pakietach: %.1f%%\n', D.detected_pct, D.t_detect_median_s, D.false_alarm_healthy_pct);
B = read_result('e16_sensor_bias');
fprintf(fid, '\n## E16. Pomiar pojemności w BMS, LIFE-ADAPT w Dubaju\n\n| pomiar | błąd czujnika prądu | rzeczywisty SOH po 10 latach | SOH według BMS |\n|---|---:|---:|---:|\n');
for k = 1:height(B)
    fprintf(fid, '| %s | %s | %.1f%% | %.1f%% |\n', B.measurement{k}, gain_error_text(B.current_gain_error_pct(k)), ...
        B.SOH_10y_pct(k), B.SOH_estimate_10y_pct(k));
end
W = read_result('e17_pessimistic_aging');
fprintf(fid, '\n## E17. Starzenie kalendarzowe jak w źródle (k_cal/0,62): SOH po 10 latach\n\n| klimat | strategia | model projektu | wariant pesymistyczny |\n|---|---|---:|---:|\n');
for k = 1:height(W)
    fprintf(fid, '| %s | %s | %.1f%% | %.1f%% |\n', W.climate{k}, strrep(W.strategy{k}, '_', '-'), W.SOH_10y_pct(k), W.SOH_10y_pessimistic_pct(k));
end
U = read_result('e18_session_uniformity');
k0 = U.flow_l_min == 20 & U.reversal_period_s == 0; k1 = U.flow_l_min == 20 & U.reversal_period_s == 120;
fprintf(fid, ['\n## E18. Pakiet z 4 modułów chłodzonych szeregowo\n\nSzybkie ładowanie przy 35°C, 20 l/min: ' ...
    'różnica temperatur modułów %.1f K, z rewersją przepływu co 120 s %.1f K.\n\n' ...
    '| klimat | strategia | model skupiony | 4 moduły | 4 moduły, rewersja | rdzeń najcieplejszego modułu |\n|---|---|---:|---:|---:|---:|\n'], ...
    U.dT_modules_max_K(k0), U.dT_modules_max_K(k1));
M = read_result('e18_lifetime_modules');
for k = 1:3:height(M)
    fprintf(fid, '| %s | %s | %.1f%% | %.1f%% | %.1f%% | %.1f°C |\n', M.climate{k}, strrep(M.strategy{k}, '_', '-'), ...
        M.SOH_pack_10y_pct(k), M.SOH_pack_10y_pct(k+1), M.SOH_pack_10y_pct(k+2), M.Tc_max_hot_module_C(k+1));
end
V = read_result('e19_multiscale_check');
fprintf(fid, '\n## E19. Doby reprezentatywne i symulacja każdego dnia: SOH po 10 latach\n\n| klimat | strategia | doby reprezentatywne | każdy dzień | różnica |\n|---|---|---:|---:|---:|\n');
for k = 1:height(V)
    fprintf(fid, '| %s | %s | %.2f%% | %.2f%% | %+.2f p.p. |\n', V.climate{k}, strrep(V.strategy{k}, '_', '-'), ...
        V.SOH_10y_representative_pct(k), V.SOH_10y_daily_pct(k), V.difference_pp(k));
end
C = read_result('e20_climate_comparison');
fprintf(fid, ['\n## E20. Model klimatu na tle norm 1991-2020\n\n' ...
    '| klimat | źródło norm | średnia roczna: normy | średnia roczna: model | RMSE średnich miesięcznych |\n|---|---|---:|---:|---:|\n']);
for k = 1:height(C)
    fprintf(fid, '| %s | %s | %.2f °C | %.2f °C | %.2f K |\n', C.climate{k}, C.source{k}, ...
        C.T_mean_normals_C(k), C.T_mean_model_C(k), C.monthly_RMSE_K(k));
end
N = read_result('e20_lifetime_normals');
fprintf(fid, '\n| klimat | strategia | SOH, sinusoida | SOH, normy | różnica |\n|---|---|---:|---:|---:|\n');
for k = 1:height(N)
    fprintf(fid, '| %s | %s | %.2f%% | %.2f%% | %+.2f p.p. |\n', N.climate{k}, strrep(N.strategy{k}, '_', '-'), ...
        N.SOH_10y_sinus_pct(k), N.SOH_10y_normals_pct(k), N.diff_pp(k));
end
f22 = fullfile(root, 'results', 'e22_simulink_blocks.csv');
if isfile(f22)
    G = read_result('e22_simulink_blocks');
    fprintf(fid, ['\n## E22. Model Simulink ze standardowych bloków i skrypt MATLAB\n\n' ...
        '| strategia | otoczenie | dojazd | czas: bloki i skrypt | Tc,max: bloki i skrypt | φ_min: bloki i skrypt | litowanie: bloki i skrypt | utrata w sesji: bloki i skrypt |\n|---|---:|---:|---:|---:|---:|---:|---:|\n']);
    for k = 1:height(G)
        fprintf(fid, '| %s | %d °C | %d min | %.2f i %.2f min | %.2f i %.2f °C | %.1f i %.1f mV | %.1f i %.1f ppm | %.1f i %.1f ppm |\n', ...
            strrep(G.strategy{k}, '_', '-'), G.Ta_C(k), G.drive_min(k), G.t_charge_blocks_min(k), G.t_charge_matlab_min(k), ...
            G.Tc_max_blocks_C(k), G.Tc_max_matlab_C(k), G.phi_min_blocks_mV(k), G.phi_min_matlab_mV(k), ...
            G.Q_pl_blocks_ppm(k), G.Q_pl_matlab_ppm(k), G.dQ_blocks_ppm(k), G.dQ_matlab_ppm(k));
    end
end
Z = read_result('e23_pareto_summary');
fprintf(fid, ['\n## E23. Front Pareto parametrów szybkiego ładowania (dojazd 15 min, od 20 do 80%% SOC)\n\n' ...
    'Siatka 144 nastaw: limit prądu, margines potencjału anody, Tref ładowania, podgrzewanie przed ładowaniem.\n\n' ...
    '| otoczenie | dopuszczalne | LIFE: czas i utrata | front przy czasie LIFE | STD-90: czas, utrata, litowanie |\n|---:|---:|---:|---:|---:|\n']);
for k = 1:height(Z)
    fprintf(fid, '| %d °C | %d z %d | %.1f min, %.0f ppm | %.0f ppm | %.1f min, %.0f ppm, %.0f ppm |\n', Z.Ta_C(k), ...
        Z.n_feasible(k), Z.n_grid(k), Z.LIFE_t_min(k), Z.LIFE_dQ_ppm(k), Z.front_dQ_at_LIFE_t_ppm(k), ...
        Z.STD90_t_min(k), Z.STD90_dQ_ppm(k), Z.STD90_plating_ppm(k));
end
Lt = read_result('e23_tuned_lifetime');
fprintf(fid, '\n| klimat | LIFE-PRO | LIFE-PRO z nastawami z frontu | różnica | energia układu termicznego |\n|---|---:|---:|---:|---:|\n');
for k = 1:height(Lt)
    fprintf(fid, '| %s | %.2f%% | %.2f%% | %+.2f p.p. | %.0f i %.0f kWh/rok |\n', Lt.climate{k}, Lt.SOH_10y_LIFE_PRO_pct(k), ...
        Lt.SOH_10y_tuned_pct(k), Lt.diff_pp(k), Lt.E_thermal_LIFE_PRO_kWh_per_year(k), Lt.E_thermal_tuned_kWh_per_year(k));
end
B = read_result('e24_bench'); Mg = read_result('e24_margins');
fprintf(fid, ['\n## E24. Regulatory chłodzenia w próbie stanowiskowej\n\n' ...
    'Skoki strat od 1 do 3 kW, zmiana Tref z 30 na 27°C, awaria 40%% chłodzenia. Najgorszy wynik dotyczy 200 losowych pakietów.\n\n' ...
    '| regulator | RMS uchybu | największy uchyb po skoku strat | po awarii | najgorszy pakiet | zmienność u na godzinę | najgorszy zapas opóźnienia |\n|---|---:|---:|---:|---:|---:|---:|\n']);
for k = 1:height(B)
    j = strcmp(Mg.controller, B.controller{k}); dl = '-';
    if any(j), dl = sprintf('%.0f s', Mg.delay_margin_worst_s(j)); end
    fprintf(fid, '| %s | %.2f K | %.2f K | %.2f K | %.2f K | %.1f | %s |\n', strrep(strrep(B.controller{k}, '_', '-'), 'HINF', 'H∞'), ...
        B.rms_load_K(k), B.peak_load_K(k), B.peak_fault_K(k), B.mc_peak_load_worst_K(k), B.activity_per_h(k), dl);
end
fs = fullfile(root, 'results', 'e24_simulink_blocks.csv');
if isfile(fs)
    fprintf(fid, '\nModel Simulink ze standardowych bloków: największa różnica Tc względem skryptu %.3f K.\n', max(readtable(fs).max_dTc_K));
end
f25 = fullfile(root, 'results', 'e25_simulink_10_lat.csv');
if isfile(f25)
    B = readtable(f25, 'TextType', 'char'); A = read_result('e25_aging_factor');
    fprintf(fid, ['\n## E25. Pętla SOH przez 10 lat w Simulinku ze standardowych bloków\n\n' ...
        '| klimat | strategia | SOH: bloki i skrypt | największa różnica SOH | Tc,max: bloki i skrypt |\n|---|---|---:|---:|---:|\n']);
    for k = 1:height(B)
        fprintf(fid, '| %s | %s | %.2f i %.2f%% | %.2f p.p. | %.1f i %.1f °C |\n', B.climate{k}, strrep(B.strategy{k}, '_', '-'), ...
            B.SOH_blocks_pct(k), B.SOH_matlab_pct(k), B.max_dSOH_pp(k), B.Tc_max_blocks_C(k), B.Tc_max_matlab_C(k));
    end
    fprintf(fid, '\nStarzenie różne od modelu, Dubaj, SOH po 10 latach:\n\n| starzenie | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |\n|---:|---:|---:|---:|---:|\n');
    for k = 1:height(A), fprintf(fid, '| %.0f%% | %.1f%% | %.1f%% | %.1f%% | %.1f%% |\n', 100*A.aging_factor(k), A.STD_90(k), A.LIFE(k), A.LIFE_ADAPT(k), A.LIFE_PRO(k)); end
end
A = read_result('e26_estimator_accuracy'); Pe = read_result('e26_parameter_errors'); Ns = read_result('e26_nasa_summary');
fprintf(fid, ['\n## E26. Estymacja SOC\n\nSymulacja: %d losowych przejazdów z błędami czujników i modelu. Pomiary: ogniwo NASA B0005, start z błędem −20 p.p.\n\n' ...
    '| estymator | RMSE, symulacja: średnia i najgorsza | RMSE, NASA: średnia i najgorsza |\n|---|---:|---:|\n'], Pe.N);
for k = 1:height(A)
    j = strcmp(Ns.estimator, A.estimator{k});
    fprintf(fid, '| %s | %.2f i %.2f p.p. | %.2f i %.2f p.p. |\n', strrep(A.estimator{k}, '_', '-'), A.rmse_mean_pp(k), A.rmse_worst_pp(k), Ns.rmse_mean_pp(j), Ns.rmse_worst_pp(j));
end
fprintf(fid, '\nBłąd RMS mnożnika rezystancji: %.1f%%, przesunięcia czujnika prądu: %.2f A.\n', Pe.r_rms_pct, Pe.offset_rms_A);
f26 = fullfile(root, 'results', 'e26_simulink_blocks.csv');
if isfile(f26), fprintf(fid, '\nModel Simulink ze standardowych bloków: największa różnica estymaty SOC względem skryptu %.1e p.p.\n', max(readtable(f26).max_dSOC_pp)); end
M = read_result('e27_mpc_sessions');
fprintf(fid, ['\n## E27. Sterowanie predykcyjne szybkim ładowaniem (od 20 do 80%% SOC, bez dojazdu)\n\n' ...
    '| stacja | otoczenie | LIFE: czas, energia, utrata | MPC: czas, energia, utrata |\n|---:|---:|---:|---:|\n']);
for k = find(strcmp(M.strategy, 'LIFE'))'
    fprintf(fid, '| %d A | %d °C | %.1f min, %.2f kWh, %.0f ppm | %.1f min, %.2f kWh, %.0f ppm |\n', M.I_station_A(k), M.Ta_C(k), ...
        M.t_charge_min(k), M.E_thermal_kWh(k), M.dQ_ppm(k), M.t_charge_min(k+1), M.E_thermal_kWh(k+1), M.dQ_ppm(k+1));
end
R = read_result('e28_robust_limit');
fprintf(fid, ['\n## E28. Limit potencjału anody przy nieznanej rezystancji, %d losowych sesji\n\n' ...
    '| limit | sesje z potencjałem poniżej 0 V | najmniejszy potencjał | średnie litowanie | mediana czasu |\n|---|---:|---:|---:|---:|\n'], height(read_result('e28_cases')));
for k = 1:height(R)
    fprintf(fid, '| %s | %.1f%% | %.1f mV | %.0f ppm | %.1f min |\n', strrep(R.limit{k}, '_', '-'), R.share_below_0V_pct(k), R.phi_worst_mV(k), R.plating_mean_ppm(k), R.t_median_min(k));
end
R = read_result('requirements_matrix');
fprintf(fid, ['\n## Macierz wymagań (10 lat)\n\n' ...
    'W1: SOH ≥ 80%%. W2: czas do 80%% SOH ≥ 10 lat. W3: strata z litowania < 0,05 p.p. W4: T_c,max < 40 °C.\n\n' ...
    '| strategia | Opole | Madryt | Dubaj |\n|---|---|---|---|\n']);
us = unique(R.strategy, 'stable');
for k = 1:numel(us)
    cells = cell(1, 3); cl = {'opole', 'madryt', 'dubaj'};
    for c = 1:3
        r = R(strcmp(R.strategy, us{k}) & strcmp(R.climate, cl{c}), :);
        f = logical([r.W1 r.W2 r.W3 r.W4]); w = {'W1', 'W2', 'W3', 'W4'};
        if all(f), cells{c} = 'spełnione'; else, cells{c} = ['niespełnione: ' strjoin(w(~f), ', ')]; end
    end
    fprintf(fid, '| %s | %s | %s | %s |\n', strrep(us{k}, '_', '-'), cells{:});
end
B = read_result('e21_charging_benchmark');
fprintf(fid, ['\n## E21. Szybkie ładowanie od 10 do 80%% przy 25°C na tle samochodów seryjnych\n\n' ...
    'Dane samochodów: szacunki EV Database.\n\n| pojazd | pojemność użytkowa | czas | moc średnia | średni C-rate |\n|---|---:|---:|---:|---:|\n']);
for k = 1:height(B)
    fprintf(fid, '| %s | %.1f kWh | %.1f min | %.0f kW | %.2fC |\n', B.vehicle{k}, B.usable_kWh(k), ...
        B.t_10_80_min(k), B.P_avg_10_80_kW(k), B.C_avg(k));
end
clear cleaner
decimal_commas(fullfile(root, 'results', 'PODSUMOWANIE.md'));
end

function decimal_commas(f)
%DECIMAL_COMMAS  Zamienia kropkę dziesiętną na przecinek w pliku tekstowym.
s = regexprep(fileread(f, 'Encoding', 'UTF-8'), '(\d)\.(\d)', '$1,$2');
fid = fopen(f, 'w', 'n', 'UTF-8');
fwrite(fid, s, 'char');
fclose(fid);
end

function czas(nazwa, t)
fprintf('%s zakończone, czas %.0f s\n', nazwa, toc(t));
end

function s = gain_error_text(x)
if isnan(x)
    s = '-';
elseif x == 0
    s = '0%';
else
    s = sprintf('%+.0f%%', x);
end
end
