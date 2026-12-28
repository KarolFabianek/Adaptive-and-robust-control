function przewodnik(start, tryb)
%PRZEWODNIK  Cały projekt krok po kroku: wyjaśnienie, obliczenia na żywo, wykres i wniosek.
%
%   przewodnik              14 rozdziałów, Enter przechodzi dalej, q kończy
%   przewodnik(7)           start od rozdziału 7
%   przewodnik(1, 'auto')   bez zatrzymywania
if nargin < 1, start = 1; end
if nargin < 2, tryb = ''; end
root = bms_setup();
P = bms_params();
S = plot_style();
rozdz = {@rozdzial_obiekt, @rozdzial_anoda, @rozdzial_starzenie, @rozdzial_gain_scheduling, @rozdzial_ladowanie, @rozdzial_rls, @rozdzial_stabilnosc, @rozdzial_awaria, @rozdzial_10_lat, @rozdzial_odpornosc, @rozdzial_moduly, ...
    @rozdzial_metody, @rozdzial_simulink, @rozdzial_wymagania};
for k = start:numel(rozdz)
    fprintf('\n%s\n', repmat('=', 1, 88));
    fprintf('  %d/%d  ', k, numel(rozdz));
    rozdz{k}(P, S, k, root);
    drawnow;
    if strcmp(tryb, 'auto') || k == numel(rozdz), continue, end
    if strcmpi(strtrim(input('\n  Enter: dalej, q: koniec  ', 's')), 'q'), return, end
end
fprintf('\n  Dalej: panel (aplikacja BTMS Studio), open_system(''simulink/btms_bloki.slx''), start_here, run_all.\n\n');
end

%% 1
function rozdzial_obiekt(P, S, k, root)
wypisz_opis('Obiekt: co nagrzewa baterię', { ...
    'Pakiet 96s50p ma 4800 ogniw, 60,5 kWh i rezystancję 53,8 mOhm. Straty rosną z kwadratem prądu.'
    'Czujnik mierzy powierzchnię Ts. Rdzeń Tc jest cieplejszy, więc sterownik go estymuje.'
    'Cc dTc/dt = I^2 R - Gcs (Tc - Ts)'
    'Cs dTs/dt = Gcs (Tc - Ts) - Gamb (Ts - Ta) - Qchl'});
I = 0:5:300; [R0, R1] = cell_resistance(P, 25, 0.5, 1); R = P.ns*(R0 + R1)/P.np;
x = [25; 25; 0.2; 0]; n = 1200; X = zeros(n, 2);
for i = 1:n
    x = pack_step(P, x, 300, 0, 25, 1, 1); X(i, :) = x(1:2)';
end
nowe_okno(k, 'Obiekt');
nexttile; plot(I, I.^2*R/1000, 'Color', S.red); yline(P.Qcool_max/1000, '--', 'moc chłodzenia 6,5 kW', 'Color', S.blue);
ylim([0 8]); xlabel('Prąd pakietu [A]'); ylabel('Straty [kW]'); title('Straty cieplne przy 25°C');
nexttile; plot((1:n)/60, X); yline(P.T_lim, '--', '40°C', 'Color', S.red);
xlabel('Czas [min]'); ylabel('Temperatura [°C]'); legend('rdzeń T_c', 'powierzchnia T_s', 'Location', 'northwest');
title('Ładowanie 300 A bez chłodzenia');
t40 = find(X(:, 1) > P.T_lim, 1)/60;
pokaz_obraz(k, root, 'schemat_modelu');
wypisz_wniosek(sprintf('Przy 300 A powstaje %.1f kW ciepła. Bez chłodzenia rdzeń przekracza 40°C po %.1f min.', 300^2*R/1000, t40));
end

%% 2
function rozdzial_anoda(P, S, k, ~)
wypisz_opis('Anoda: dlaczego zimą nie wolno ładować szybko', { ...
    'Potencjał anody phi = U_an(SOC) - I R_an(T). Poniżej 0 V na graficie osadza się metaliczny lit.'
    'R_an rośnie w niskiej temperaturze (prawo Arrheniusa), więc bezpieczny prąd maleje.'
    'Typowy BMS korzysta ze stałej tablicy. Tutaj limit wynika z modelu i uwzględnia też starzenie.'});
T = -10:1:40; C = zeros(size(T)); s80 = 0.8;
for i = 1:numel(T)
    [~, ~, Ra] = cell_resistance(P, T(i), s80, 1);
    C(i) = (anode_ocp(P, s80) - P.phi_margin)/Ra/P.Q_cell_Ah;
end
soc = linspace(0.05, 1, 100);
nowe_okno(k, 'Anoda');
nexttile; plot(100*soc, 1000*arrayfun(@(s) anode_ocp(P, s), soc), 'Color', S.orange); yline(0, '--', 'osadzanie litu', 'Color', S.red);
ylim([-20 300]); xlabel('SOC [%]'); ylabel('Potencjał anody [mV]'); title('Anoda pracuje blisko potencjału litu');
nexttile; plot(T, C, 'Color', S.blue); hold on; plot(P.std_T, P.std_C, '--', 'Color', S.grey);
xlim([-10 40]); ylim([0 3.5]); xlabel('Temperatura rdzenia [°C]'); ylabel('Prąd [C]');
legend('limit z modelu anody, SOC 80%', 'tablica typowego BMS', 'Location', 'northwest'); title('Bezpieczny prąd ładowania');
wypisz_wniosek(sprintf('Bezpieczny prąd przy SOC 80%%: %.2fC w 0°C i %.2fC w 25°C. Podgrzanie baterii jest warunkiem szybkiego ładowania.', ...
    C(T == 0), C(T == 25)));
end

%% 3
function rozdzial_starzenie(P, S, k, ~)
wypisz_opis('Starzenie: co zużywa baterię', { ...
    'Utrata pojemności ma trzy składniki: kalendarzowy, cykliczny i litowanie.'
    'Kalendarzowy rośnie z temperaturą i SOC także na postoju: Q = k t^0,75, Ea = 58 kJ/mol.'
    'Auto stoi ponad 90% czasu, dlatego o trwałości decyduje głównie postój.'});
T = 10:1:45; soc = [0.5 0.8 1.0]; Q = zeros(numel(T), 3);
for i = 1:numel(T)
    for j = 1:3
        s = aging_stress(P, T(i), soc(j), 0, 0, 86400);
        Q(i, j) = 100*P.k_cal*(3650*s(1))^P.z_cal;
    end
end
nowe_okno(k, 'Starzenie', 1);
nexttile; plot(T, Q); yline(20, '--', 'koniec życia, 80% SOH', 'Color', S.red, 'LabelHorizontalAlignment', 'left');
xlabel('Temperatura postoju [°C]'); ylabel('Utrata pojemności po 10 latach [%]'); ylim([0 60]);
legend('SOC 50%', 'SOC 80%', 'SOC 100%', 'Location', 'northwest'); title('Dziesięć lat samego postoju');
wypisz_wniosek(sprintf('Postój w 35°C zabiera %.0f%% pojemności przy SOC 100%% i %.0f%% przy SOC 50%%.', Q(T == 35, 3), Q(T == 35, 1)));
end

%% 4
function rozdzial_gain_scheduling(P, S, k, root)
wypisz_opis('Gain scheduling: regulator zmienia nastawy z punktem pracy', { ...
    'Odbiór ciepła to Gcool u (Ts - Tchill). Gdy powierzchnia stygnie, wzmocnienie obiektu maleje.'
    'Stały regulator PI zwalnia. Harmonogram mnoży nastawy przez k = 17 K/(Ts - Tchill), od 1 do 3.'
    'To adaptacja w torze otwartym: zmiana jest znana z fizyki, więc nie trzeba jej estymować.'});
pokaz_obraz(k, root, 'schemat_ukladu');
rho = 3:0.25:20; kk = zeros(size(rho));
for i = 1:numel(rho), [~, ~, kk(i)] = gs_gains(P, P.T_chill + rho(i), 1); end
nowe_okno(k, 'Gain scheduling');
nexttile; plot(rho, kk, 'Color', S.green); ylim([0 3.5]);
xlabel('\rho = T_s - T_{chill} [K]'); ylabel('Mnożnik nastaw k'); title('Harmonogram nastaw');
nexttile; hold on
Tm = zeros(1, 2); n = {'PI', 'GS'};
for j = 1:2
    [r, L] = simulate_session(P, strategy_config(P, n{j}), struct('Ta', 25, 'drive_s', 0));
    plot(L.t/60, L.Tc, 'Color', S.col(n{j}), 'DisplayName', n{j}); Tm(j) = r.Tc_max;
end
xlabel('Czas [min]'); ylabel('T_c [°C]'); legend('Location', 'southeast'); title('Szybkie ładowanie przy 25°C');
wypisz_wniosek(sprintf('Ten sam czas ładowania, rdzeń chłodniejszy o %.2f K.', Tm(1) - Tm(2)));
end

%% 5
function rozdzial_ladowanie(P, S, k, ~)
wypisz_opis('Szybkie ładowanie zimą: typowy BMS i strategia LIFE', { ...
    'Otoczenie 0°C, 15 minut jazdy do ładowarki, ładowanie od 20 do 80%.'
    'STD-90 ładuje zimną baterię według tablicy. LIFE podgrzewa ją w drodze do 22°C.'
    'Prąd jest najmniejszym z sześciu limitów: ładowarka, profil, temperatura, tablica, anoda, napięcie.'});
n = {'STD_90', 'LIFE'}; r = cell(1, 2); L = r;
for j = 1:2
    [r{j}, L{j}] = simulate_session(P, strategy_config(P, n{j}), struct('Ta', 0, 'soc_plug', 0.2));
end
nowe_okno(k, 'Szybkie ładowanie');
nexttile; hold on
for j = 1:2, plot(L{j}.t/60, L{j}.Tc, 'Color', S.col(n{j}), 'DisplayName', S.short(n{j})); end
xline(0, ':', 'HandleVisibility', 'off'); xlabel('Czas od podłączenia [min]'); ylabel('T_c [°C]'); legend('Location', 'southeast'); title('Temperatura rdzenia');
nexttile; hold on
for j = 1:2, q = L{j}.t > 0; plot(L{j}.t(q)/60, L{j}.I(q), 'Color', S.col(n{j})); end
xlabel('Czas od podłączenia [min]'); ylabel('Prąd [A]'); title('Prąd ładowania');
wypisz_wniosek(sprintf('Czas %.1f min zamiast %.1f min. Podgrzewanie kosztuje %.2f kWh i eliminuje litowanie.', ...
    r{2}.t_charge_min, r{1}.t_charge_min, r{2}.E_TM_precond_kWh));
end

%% 6
function rozdzial_rls(P, S, k, ~)
wypisz_opis('Identyfikacja RLS: sterownik uczy się parametrów ogniwa', { ...
    'Model y(k) = a y(k-1) + b0 I(k) + b1 I(k-1), rezystancja R0 = b0.'
    'W 10. minucie rezystancja rośnie skokowo o 30%. Estymator nie zna tej chwili.'
    'Współczynnik zapominania 0,995 oznacza pamięć około 200 s. Bez zapominania zmiana znika w średniej.'});
rs = RandStream('mt19937ar', 'Seed', 4); N = 1500; I = repelem(-4 + 6*rand(rs, 50, 1), 30);
a = exp(-1/P.tau1); V = 0; y = zeros(N, 1); R0 = P.R0_ref*(1 + 0.3*((1:N)' > 600));
for i = 1:N
    y(i) = V + R0(i)*I(i) + 1e-3*randn(rs);
    V = V*a + P.R1_ref*(R0(i)/P.R0_ref)*(1 - a)*I(i);
end
lam = [0.995 1]; E = nan(N, 2);
for j = 1:2
    th = [0.9; 0.02; -0.01]; Pc = 1e3*eye(3);
    for i = 2:N
        f = [y(i-1); I(i); I(i-1)]; K = Pc*f/(lam(j) + f'*Pc*f);
        th = th + K*(y(i) - f'*th); Pc = (Pc - K*f'*Pc)/lam(j); E(i, j) = th(2);
    end
end
nowe_okno(k, 'RLS', 1);
nexttile; plot((1:N)/60, 1e3*R0, 'k'); hold on
plot((1:N)/60, 1e3*E(:, 1), 'Color', S.blue); plot((1:N)/60, 1e3*E(:, 2), '--', 'Color', S.orange);
ylim([10 30]); xlabel('Czas [min]'); ylabel('R_0 [m\Omega]'); title('Estymata rezystancji omowej');
legend('wartość rzeczywista', 'RLS, zapominanie 0,995', 'RLS bez zapominania', 'Location', 'northwest');
m = 1e3*mean(E(end-100:end, :));
wypisz_wniosek(sprintf('Wartość rzeczywista %.1f mOhm. Z zapominaniem %.1f, bez zapominania %.1f mOhm.', 1e3*R0(end), m));
end

%% 7
function rozdzial_stabilnosc(~, ~, k, root)
wypisz_opis('Stabilność odporna: jeden dowód dla wszystkich wariantów', { ...
    'Stabilność w każdym punkcie pracy osobno nie wystarcza, gdy punkt pracy szybko się zmienia.'
    'Szukamy jednej macierzy P > 0, dla której A''P + PA + 2 alfa P < 0 w każdym wariancie.'
    'Warianty: rho od 4 do 20 K, przewodności +/-20%, pojemności cieplne +/-10%. Model liniowy, siatka punktów.'
    'Wynik zapisany. Obliczenia od nowa: exp10_robust_stability.'});
G = readtable(fullfile(root, 'results', 'e10_common_lyapunov.csv'));
M = readtable(fullfile(root, 'results', 'e10_robust_margins.csv'));
pokaz_obraz(k, root, 'e10_robust_stability');
wypisz_wniosek(sprintf('Wspólna funkcja Lapunowa istnieje dla %d wariantów. Pętla znosi co najmniej %.1f min opóźnienia.', ...
    G.grid_matrices(2), min(M.GS_delay_worst_min)));
end

%% 8
function rozdzial_awaria(P, S, k, ~)
wypisz_opis('Awaria chłodzenia: sterowanie odporne i adaptacyjne', { ...
    'W 5. minucie ładowania sprawność chłodzenia spada do 20%. Sterownik o tym nie wie.'
    'SMC (odporny) reaguje szybko i silnie na każde odchylenie, ale nie szuka przyczyny.'
    'ADAPT estymuje sprawność z bilansu ciepła metodą RLS, zgłasza alarm i od razu dobiera prąd.'});
c = {'GS', 'GS_SAFE', 'SMC', 'ADAPT'}; nm = {'GS bez nadzoru', 'GS-SAFE', 'SMC', 'ADAPT'}; cl = {S.red, S.orange, S.blue, S.green};
nowe_okno(k, 'Awaria chłodzenia'); r = cell(1, 4);
a1 = nexttile; hold on; a2 = nexttile; hold on
for j = 1:4
    [r{j}, L] = simulate_fault(P, P, c{j}, struct('theta', 0.2)); L = L(1:end-1, :);
    plot(a1, L(:, 1)/60, L(:, 4), 'Color', cl{j}, 'DisplayName', nm{j});
    plot(a2, L(:, 1)/60, L(:, 2), 'Color', cl{j});
end
yline(a1, P.T_lim, '--', '40°C', 'Color', S.red, 'HandleVisibility', 'off'); legend(a1, 'Location', 'northwest');
xline(a1, 5, ':', 'HandleVisibility', 'off'); xline(a2, 5, ':'); ylim(a1, [28 48]); ylim(a2, [0 320]);
xlabel(a1, 'Czas [min]'); ylabel(a1, 'T_c [°C]'); title(a1, 'Temperatura rdzenia');
xlabel(a2, 'Czas [min]'); ylabel(a2, 'Prąd [A]'); title(a2, 'Prąd ładowania');
wypisz_wniosek(sprintf('GS osiąga %.1f°C, SMC %.1f°C, ADAPT %.1f°C. Alarm po %d s, ładowanie ADAPT dłuższe o %.1f min niż SMC.', ...
    r{1}.Tc_max, r{3}.Tc_max, r{4}.Tc_max, round(r{4}.t_detect_s), r{4}.t_min - r{3}.t_min));
end

%% 9
function rozdzial_10_lat(P, S, k, ~)
wypisz_opis('Dziesięć lat w Dubaju: pętla stanu zdrowia', { ...
    'Raz w miesiącu sterownik mierzy pojemność i porównuje ją z planem, który kończy się na 82%.'
    'Regulator PI ustala poziom ochrony lambda od 0 do 1. Lambda zmienia SOC, prąd i progi chłodzenia.'
    'Obliczenia 3 x 120 miesięcy trwają kilkanaście sekund.'});
n = {'STD_100', 'LIFE', 'LIFE_PRO'}; SOH = zeros(1, 3); M = cell(1, 3);
for j = 1:3
    [M{j}, i] = simulate_lifetime(P, n{j}, 'dubaj'); SOH(j) = 100*i.SOH_10y;
    fprintf('  %-9s SOH po 10 latach: %s%%\n', S.short(n{j}), num_pl(SOH(j), 1));
end
nowe_okno(k, 'Dziesięć lat');
nexttile; hold on
for j = 1:3, plot([0; M{j}.t_years], 100*[1; M{j}.SOH], 'Color', S.col(n{j}), 'DisplayName', S.short(n{j})); end
t = linspace(0, 10, 100)'; plot(t, 100*soh_reference(P, t), ':', 'Color', S.navy, 'DisplayName', 'plan');
yline(80, '--', 'Color', S.red, 'HandleVisibility', 'off');
xlabel('Lata'); ylabel('SOH [%]'); legend('Location', 'southwest'); title('Stan zdrowia baterii');
nexttile; plot(M{3}.t_years, M{3}.lambda, 'Color', S.purple); ylim([0 1.05]);
xlabel('Lata'); ylabel('\lambda'); title('Poziom ochrony, LIFE-PRO');
wypisz_wniosek(sprintf('Typowy BMS kończy z %.1f%%, LIFE-PRO z %.1f%%. Wymaganie 80%% jest spełnione.', SOH(1), SOH(3)));
end

%% 10
function rozdzial_odpornosc(~, ~, k, root)
wypisz_opis('Odporność: co jeśli model starzenia się myli', { ...
    'Losujemy 50 pakietów: starzenie, rezystancje, chłodzenie, klimat i kształt degradacji.'
    'Sterownik zna tylko wartości nominalne.'
    'Wynik zapisany. Obliczenia od nowa: exp06_monte_carlo(50), około 30 min.'});
T = readtable(fullfile(root, 'results', 'e06_monte_carlo_stats_madryt.csv'), 'TextType', 'string');
pokaz_obraz(k, root, 'e06_monte_carlo_madryt');
wypisz_wniosek(sprintf('Wymaganie 80%% spełnia %.0f%% pakietów z typowym BMS i %.0f%% z pętlą stanu zdrowia.', ...
    T.P_meet_80_pct(T.strategy == "STD_90"), T.P_meet_80_pct(T.strategy == "LIFE_ADAPT")));
end

%% 11
function rozdzial_moduly(P, S, k, ~)
wypisz_opis('Pakiet z czterech modułów: gradient temperatury w obiegu cieczy', { ...
    'Ciecz płynie kolejno przez 4 moduły i nagrzewa się, więc moduł przy wylocie jest najcieplejszy.'
    'Starzenie liczymy dla każdego modułu osobno, a pojemność pakietu wyznacza najsłabszy moduł.'
    'Zmiana kierunku przepływu co 120 s zamienia rolami moduły przy wlocie i wylocie.'});
P.n_mod = 4;
o = struct('Ta', 35, 'soc_plug', 0.2, 'drive_s', 0);
nowe_okno(k, 'Pakiet z modułów');
nm = {'stały kierunek przepływu', 'rewersja co 120 s'}; cl = {S.red, S.green}; dT = zeros(1, 2);
a1 = nexttile; hold on; a2 = nexttile; hold on
for j = 1:2
    P.flow_rev_s = 120*(j - 1);
    [~, L] = simulate_session(P, strategy_config(P, 'LIFE'), o);
    dT(j) = max(L.Tc_hot - L.Tc_cold);
    plot(a1, L.t/60, L.Tc_hot, 'Color', cl{j}, 'DisplayName', [nm{j} ', moduł najcieplejszy']);
    plot(a1, L.t/60, L.Tc_cold, '--', 'Color', cl{j}, 'DisplayName', [nm{j} ', moduł najzimniejszy']);
    plot(a2, L.t/60, L.Tc_hot - L.Tc_cold, 'Color', cl{j}, 'DisplayName', nm{j});
end
xlabel(a1, 'Czas [min]'); ylabel(a1, 'T_c [°C]'); title(a1, 'Szybkie ładowanie przy 35°C, 20 l/min'); legend(a1, 'Location', 'southoutside', 'NumColumns', 2);
xlabel(a2, 'Czas [min]'); ylabel(a2, 'Różnica temperatur modułów [K]'); title(a2, 'Równomierność temperatury'); legend(a2, 'Location', 'southoutside', 'NumColumns', 2);
wypisz_wniosek(sprintf('Różnica temperatur modułów wynosi %.1f K, a z rewersją przepływu %.1f K. Wyniki 10 lat: exp18_module_uniformity.', dT(1), dT(2)));
end

%% 12
function rozdzial_metody(P, S, k, ~)
wypisz_opis('Regulatory optymalny, odporny i adaptacyjny w tej samej próbie', { ...
    'LQI minimalizuje sumę ważonych kwadratów uchybu i sterowania. Wzmocnienie daje równanie Riccatiego.'
    'H-nieskończoność gwarantuje stabilność dla wzmocnienia chłodzenia zmienionego o 67%.'
    'MRAC porównuje pakiet z modelem odniesienia i szacuje sprawność chłodzenia.'
    'Próba: straty 1, 3 i 1,5 kW, zmiana Tref z 30 na 27°C, w 120. minucie awaria 40% chłodzenia.'});
D = design_regulators(P); sc = bench_scenario(); m = sc.t/60; Z = cell(1, 7);
nowe_okno(k, 'Regulatory');
a1 = nexttile; hold on; a2 = nexttile; hold on
for c = 1:7
    L = simulate_bench(P, D, S.reg.keys{c}, sc, [1 1 1 1 1 15 0.05]);
    Z{c} = bench_metrics(L, sc);
    plot(a1, m, L.Tc, 'Color', S.reg.col{c}, 'DisplayName', S.reg.short{c});
    fprintf('  %-6s uchyb po skoku strat %s K, po awarii %s K, zmienność sterowania %s na godzinę\n', S.reg.short{c}, ...
        num_pl(Z{c}.peak_load, 2), num_pl(Z{c}.peak_fault, 2), num_pl(Z{c}.activity, 1));
end
plot(a2, m, 100*L.eta, 'Color', S.red, 'DisplayName', 'estymata MRAC');
stairs(a2, m, 100*sc.theta, 'k--', 'DisplayName', 'wartość rzeczywista');
xlabel(a1, 'Czas [min]'); ylabel(a1, 'T_c [°C]'); title(a1, 'Temperatura rdzenia'); legend(a1, 'Location', 'eastoutside'); xlim(a1, [0 180]);
xlabel(a2, 'Czas [min]'); ylabel(a2, 'Sprawność chłodzenia [%]'); title(a2, 'Adaptacja MRAC'); legend(a2, 'Location', 'southwest');
xlim(a2, [0 180]); ylim(a2, [40 120]);
wypisz_wniosek(sprintf(['Uchyb po skoku strat maleje z %.1f K (PI) do %.1f K (LQI). Po awarii MRAC ma %.2f K, LQI %.2f K. ' ...
    'Ceną jest częsta zmiana sterowania. Pełne porównanie: exp24_regulator_methods, model Simulink: run_bench_blocks.'], ...
    Z{1}.peak_load, Z{4}.peak_load, Z{7}.peak_fault, Z{4}.peak_fault));
end

%% 13
function rozdzial_simulink(~, ~, k, root)
wypisz_opis('Trzy pętle sterowania w Simulinku ze standardowych bloków', { ...
    'btms_bloki: sesja szybkiego ładowania z podgrzewaniem, limitem prądu, GS-PI, obserwatorem i starzeniem.'
    'btms_regulatory: PI, GS, LQI, H-nieskończoność, SMC i MRAC w próbie z awarią chłodzenia.'
    'btms_10_lat: starzenie, pomiar pojemności, estymator RLS i regulator PI poziomu ochrony.'
    'Żaden z tych modeli nie zawiera bloków MATLAB Function. Dwuklik na podsystemie pokazuje bloki w środku.'});
A = readtable(fullfile(root, 'results', 'e22_simulink_blocks.csv'));
B = readtable(fullfile(root, 'results', 'e24_simulink_blocks.csv'));
C = readtable(fullfile(root, 'results', 'e25_simulink_10_lat.csv'));
for f = {'e22_simulink_bloki', 'e24_simulink_bloki', 'e25_simulink_bloki'}, pokaz_obraz(k, root, f{1}); end
wypisz_wniosek(sprintf(['Największe różnice względem skryptu: czas ładowania %.2f min, temperatura rdzenia %.3f K, SOH przez 10 lat %.2f p.p. ' ...
    'Uruchomienie: panel, zakładka Simulink, albo open_system(''simulink/btms_10_lat.slx'').'], ...
    max(abs(A.t_charge_blocks_min - A.t_charge_matlab_min)), max(B.max_dTc_K), max(C.max_dSOH_pp)));
end

%% 14
function rozdzial_wymagania(~, ~, k, root)
wypisz_opis('Czy wymagania są spełnione i czy nastawy są najlepsze', { ...
    'Macierz zbiera cztery kryteria po 10 latach: SOH, lata do 80%, litowanie i temperaturę rdzenia.'
    'Front Pareto (E23) porównuje 144 nastawy szybkiego ładowania: czas i utratę pojemności w sesji.'
    'Wyniki zapisane. Obliczenia od nowa: make_requirements i exp23_charging_pareto, około 3 min.'});
M = readtable(fullfile(root, 'results', 'requirements_matrix.csv'), 'TextType', 'string');
L = readtable(fullfile(root, 'results', 'e23_tuned_lifetime.csv'), 'TextType', 'string');
pokaz_obraz(k, root, 'macierz_wymagan');
pokaz_obraz(k, root, 'e23_charging_pareto');
wypisz_wniosek(sprintf(['Wszystkie kryteria w trzech klimatach spełnia tylko LIFE-PRO (%d z %d klimatów). ' ...
    'Nastawy z frontu Pareto dodają mu od %.2f do %.2f p.p. SOH po 10 latach.'], ...
    sum(M.all_met(M.strategy == "LIFE_PRO")), nnz(M.strategy == "LIFE_PRO"), min(L.diff_pp), max(L.diff_pp)));
end

%% Funkcje pomocnicze
function wypisz_opis(tytul, linie)
fprintf('%s\n\n', tytul);
fprintf('  %s\n', linie{:});
fprintf('\n');
end

function wypisz_wniosek(s)
fprintf('  Wniosek: %s\n', regexprep(s, '(\d)\.(\d)', '$1,$2'));
end

function nowe_okno(k, nazwa, n)
if nargin < 3, n = 2; end
figure('Name', sprintf('%d. %s', k, nazwa), 'NumberTitle', 'off', 'Position', [80 120 560*n + 80 430]);
jasny_motyw();
tiledlayout(1, n, 'TileSpacing', 'compact', 'Padding', 'compact');
end

function pokaz_obraz(k, root, plik)
A = imread(fullfile(root, 'figures', [plik '.png']));
figure('Name', sprintf('%d. %s', k, plik), 'NumberTitle', 'off', 'Position', [80 120 1200 round(1200*size(A, 1)/size(A, 2))]);
axes('Position', [0 0 1 1]); image(A); axis image off
end

function jasny_motyw()
try
    theme(gcf, 'light');
catch
end
end
