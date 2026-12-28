%% LAB 5. Modele Simulink: szybkie ładowanie ze strategią LIFE
% Sterowanie adaptacyjne i odporne, BTMS. Karol Fabianek, Paweł Fortuna
%
% Cel: uruchomić trzy modele Simulink, obejrzeć sygnały w blokach Scope
% i porównać wyniki ze skryptem MATLAB. Laboratorium wymaga Simulinka.
% Model btms_life_simulink używa bloków MATLAB Function (sekcje 1 do 4).
% Modele btms_bloki (sekcja 5) i btms_10_lat (sekcja 6) składają się wyłącznie
% ze standardowych bloków.
% Pierwsza kompilacja modelu trwa dłużej niż kolejne uruchomienia.

%% 1. Przygotowanie i budowa modelu
if ~exist('bms_setup', 'file'), cd('..'); end
bms_setup;
P = bms_params();
mdl = 'btms_life_simulink';
if ~exist(fullfile('simulink', [mdl '.slx']), 'file')
    build_btms_simulink(mdl);
end

%% 2. Zmienne modelu w przestrzeni roboczej (model działa też z przycisku Run)
Ta = 0;                                   % temperatura otoczenia, można zmienić i uruchomić ponownie
cfg = rmfield(strategy_config(P, 'LIFE'), 'name');
simp = struct('dt', 1, 'Ta', Ta, 'T0', Ta, 'SOH0', 1, 'soc_target', 0.80, ...
    'x0', [Ta; Ta; 0.20; 0], 't_stop', 7200, 'T_heat', P.T_precond);
simp.gs_rho_bp = -10:0.02:60;
simp.gs_k_tab = arrayfun(@(r) min(P.gs_max, max(P.gs_min, P.rho0/max(r, P.rho0/P.gs_max))), simp.gs_rho_bp);

%% 3. Otwarcie modelu i symulacja
if usejava('desktop'), open_system(fullfile('simulink', [mdl '.slx'])); else, load_system(fullfile('simulink', [mdl '.slx'])); end
% W oknie Simulinka: przycisk Run, potem dwuklik na bloku Scope "Temperatury i SOC".
so = sim(mdl);
x = so.log_x;
fprintf('Simulink: %d kroków, %.1f min, Tc,max = %.2f °C\n', size(x, 1), size(x, 1)/60, max(x(:, 1)));

%% 4. Porównanie ze skryptem MATLAB
[r, lg] = simulate_session(P, strategy_config(P, 'LIFE'), struct('Ta', Ta, 'drive_s', 0, 'soc_plug', 0.20));
n = min(size(x, 1), numel(lg.Tc));
fprintf('MATLAB:   %.1f min, Tc,max = %.2f °C, największa różnica Tc = %.1e K\n', r.t_charge_min, r.Tc_max, max(abs(x(1:n, 1) - lg.Tc(1:n))));
figure; plot((1:size(x, 1))/60, x(:, 1), lg.t/60, lg.Tc, '--', 'LineWidth', 1.5); grid on
xlabel('Czas [min]'); ylabel('Temperatura rdzenia [°C]'); legend('Simulink', 'MATLAB');
title('Temperatura rdzenia w modelu Simulink i w skrypcie MATLAB');

%% 5. Model ze standardowych bloków (bez MATLAB Function)
if ~exist(fullfile('simulink', 'btms_bloki.slx'), 'file'), build_btms_blocks(); end
btms_blocks_params(Ta, 'LIFE', 1, 0);      % P i sb w przestrzeni roboczej, bez dojazdu (drive_s = 0)
if usejava('desktop'), open_system(fullfile('simulink', 'btms_bloki.slx')); else, load_system(fullfile('simulink', 'btms_bloki.slx')); end
% Dwuklik na podsystemie "Pakiet 96s50p" albo "Regulator temperatury GS-PI" pokazuje bloki w środku.
sb_out = sim('btms_bloki');
fprintf('Bloki:    %.1f min, Tc,max = %.2f °C, phi_min = %.1f mV\n', sb_out.log_t(end)/60, max(sb_out.log_Tc), 1000*min(sb_out.log_phi(sb_out.log_I > 1)));
fprintf('MATLAB:   %.1f min, Tc,max = %.2f °C, phi_min = %.1f mV\n', r.t_charge_min, r.Tc_max, r.phi_min_mV);
figure; plot(sb_out.log_t/60, sb_out.log_Tc, lg.t/60, lg.Tc, '--', 'LineWidth', 1.5); grid on
xlabel('Czas [min]'); ylabel('Temperatura rdzenia [°C]'); legend('Simulink z bloków', 'MATLAB');
title('Model ze standardowych bloków i skrypt MATLAB');

%% 6. Pętla SOH przez 10 lat ze standardowych bloków
if ~exist(fullfile('simulink', 'btms_10_lat.slx'), 'file'), build_soh_blocks(); end
soh_blocks_params('LIFE_PRO', 'dubaj');    % strategia, klimat, mnożnik starzenia, błąd czujnika prądu
if usejava('desktop'), open_system(fullfile('simulink', 'btms_10_lat.slx')); else, load_system(fullfile('simulink', 'btms_10_lat.slx')); end
% Dwuklik na podsystemie "Estymator RLS" albo "Regulator PI poziomu ochrony" pokazuje bloki w środku.
s10 = sim('btms_10_lat');
fprintf('10 lat:   SOH = %.1f %%, poziom ochrony na końcu = %.2f\n', 100*s10.log_SOH(end), s10.log_lambda(end));
figure; plot(s10.log_t, 100*s10.log_SOH, s10.log_t, 100*s10.log_SOH_hat, '--', 'LineWidth', 1.5); grid on
xlabel('Lata'); ylabel('SOH [%]'); legend('rzeczywisty', 'estymata RLS'); title('Pętla SOH ze standardowych bloków');

%% ZADANIA
% Z1. W bloku "Harmonogram GS k(rho)" ustaw tablicę samych jedynek (simp.gs_k_tab(:) = 1).
%     Otrzymuje się zwykły regulator PI. Porównaj Tc,max przy Ta = 25°C.
% Z2. Zmień Ta na -10. Ile trwa ładowanie i dlaczego prąd na początku jest mniejszy?
% Z3. Dodaj blok Scope na wyjściu bloku "Regulator ładowania CC-CV" i obejrzyj fazę CV na końcu ładowania.
% Z4. W modelu btms_bloki wywołaj btms_blocks_params(0, 'STD_90') i uruchom symulację.
%     Odczytaj w Scope "Prąd i potencjał anody", kiedy potencjał anody spada poniżej zera.
% Z5. W podsystemie "Regulator temperatury GS-PI" odłącz blok AND anti-windupu (wejście
%     integratora stale włączone). Porównaj Tc,max przy Ta = 35°C z modelem oryginalnym.
% Z6. Wywołaj btms_blocks_params(-10, 'LIFE', 1, 900): 15 min jazdy z podgrzewaniem przed ładowaniem.
%     Odczytaj z bloków Display czas ładowania, Tc,max i utratę pojemności w sesji.
%     Powtórz dla 'STD_90' i porównaj wskazanie bloku "Wymaganie 4".
% Z7. Wywołaj soh_blocks_params('LIFE_PRO', 'dubaj', 1.2) i soh_blocks_params('LIFE', 'dubaj', 1.2).
%     O ile p.p. sprzężenie od SOH zmniejsza skutek szybszego starzenia?
