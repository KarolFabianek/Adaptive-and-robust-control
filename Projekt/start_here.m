%% START_HERE. Punkt wejścia do projektu (uruchomienie: F5 albo polecenie start_here)
root = bms_setup();
fprintf('\n  Sterowanie ładowaniem i temperaturą baterii pojazdu elektrycznego\n');
fprintf('  -----------------------------------------------------------------\n');
fprintf('   0  run_all                    cały projekt: testy i eksperymenty E01 do E28\n');
fprintf('   1  run_tests                  testy poprawności\n');
fprintf('   2  exp01_model_maps           charakterystyki modelu i mapy starzenia\n');
fprintf('   3  exp02_fast_charge          szybkie ładowanie, 6 strategii w 6 temperaturach\n');
fprintf('   4  exp03_gain_scheduling      regulatory PI i GS, analiza częstotliwościowa\n');
fprintf('   5  exp04_charge_temperature   optymalna temperatura ładowania\n');
fprintf('   6  exp05_lifetime             10 lat eksploatacji, 5 strategii w 3 klimatach\n');
fprintf('   7  exp06_monte_carlo          odporność na niepewność parametrów (Monte Carlo)\n');
fprintf('   8  exp07_rls_identification   identyfikacja parametrów metodą RLS\n');
fprintf('   9  exp08_nasa_validation      porównanie z danymi NASA B0005\n');
fprintf('  10  run_simulink_validation    model Simulink i porównanie ze skryptem MATLAB\n');
fprintf('  11  exp10_robust_stability     stabilność odporna, wspólna funkcja Lapunowa\n');
fprintf('  12  exp11_parking_protection   ochrona baterii na postoju w upale\n');
fprintf('  13  exp12_ablation             wkład kolejnych mechanizmów ochrony\n');
fprintf('  14  exp13_service_life         czas do 80%% SOH i koszt na 100 km\n');
fprintf('  15  exp14_sensitivity          wrażliwość na parametry i użytkowanie\n');
fprintf('  16  exp15_fault_tolerance      awaria chłodzenia, sterowanie odporne i adaptacyjne\n');
fprintf('  17  exp16_soh_estimation       pomiar pojemności w BMS i błąd czujnika prądu\n');
fprintf('  18  exp17_aging_literature     model starzenia na tle literatury i danych flotowych\n');
fprintf('  19  exp18_module_uniformity    pakiet z modułów, przepływ cieczy i jego rewersja\n');
fprintf('  20  exp19_multiscale_check     doby reprezentatywne a symulacja każdego dnia\n');
fprintf('  21  exp20_climate_normals      model klimatu na tle norm 1991-2020\n');
fprintf('  22  exp21_charging_benchmark   szybkie ładowanie na tle samochodów seryjnych\n');
fprintf('  23  run_simulink_blocks        model Simulink ze standardowych bloków (E22)\n');
fprintf('  24  exp23_charging_pareto      front Pareto parametrów szybkiego ładowania (E23)\n');
fprintf('  25  make_requirements          macierz spełnienia wymagań\n');
fprintf('  26  panel                      BTMS Studio, interaktywna aplikacja (dodatek)\n');
fprintf('  27  przewodnik                 cały projekt krok po kroku z wyjaśnieniami\n');
fprintf('  28  make_diagrams              schematy układu sterowania i modelu pakietu\n');
fprintf('  29  exp24_regulator_methods    LQI, H-nieskończoność, SMC i MRAC na tle PI i GS (E24)\n');
fprintf('  30  run_bench_blocks           regulatory E24 w Simulinku ze standardowych bloków\n');
fprintf('  31  run_soh_blocks             pętla SOH przez 10 lat w Simulinku ze standardowych bloków (E25)\n');
fprintf('  32  exp26_state_estimation     estymacja SOC filtrem Kalmana, symulacja i dane NASA (E26)\n');
fprintf('  33  run_ekf_blocks             filtr Kalmana w Simulinku ze standardowych bloków (E26)\n');
fprintf('  34  exp27_mpc_charging         sterowanie predykcyjne szybkim ładowaniem (E27)\n');
fprintf('  35  exp28_robust_anode_limit   odporny i adaptacyjny limit potencjału anody (E28)\n\n');
wybor = input('  Numer eksperymentu (Enter oznacza 0): ');
if isempty(wybor), wybor = 0; end
lista = {@run_all, @run_tests, @exp01_model_maps, @exp02_fast_charge, @exp03_gain_scheduling, ...
         @exp04_charge_temperature, @exp05_lifetime, @exp06_monte_carlo, @exp07_rls_identification, ...
         @exp08_nasa_validation, @run_simulink_validation, @exp10_robust_stability, @exp11_parking_protection, ...
         @exp12_ablation, @exp13_service_life, @exp14_sensitivity, @exp15_fault_tolerance, @exp16_soh_estimation, ...
         @exp17_aging_literature, @exp18_module_uniformity, @exp19_multiscale_check, @exp20_climate_normals, @exp21_charging_benchmark, @run_simulink_blocks, @exp23_charging_pareto, @make_requirements, @panel, @przewodnik, @make_diagrams, ...
         @exp24_regulator_methods, @run_bench_blocks, @run_soh_blocks, ...
         @exp26_state_estimation, @run_ekf_blocks, @exp27_mpc_charging, @exp28_robust_anode_limit};
if ~isscalar(wybor) || wybor ~= round(wybor) || wybor < 0 || wybor >= numel(lista)
    error('start_here:numer', 'Podaj liczbę całkowitą od 0 do %d.', numel(lista) - 1);
end
lista{wybor + 1}();
