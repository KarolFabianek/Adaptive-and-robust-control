function out = exp03_gain_scheduling()
%EXP03_GAIN_SCHEDULING  E03. Analiza regulatora chłodzenia: PI i gain scheduling.
%
%   1. Linearyzacja pętli termicznej w punktach pracy rho = Ts - Tchill
%      od 4 do 20 K i analiza częstotliwościowa (bez Control System Toolbox):
%      pulsacja odcięcia, zapas fazy i bieguny układu zamkniętego.
%   2. Odpowiedź modelu zlinearyzowanego na skok strat cieplnych o 1 kW.
%   3. Porównanie nieliniowe z wykładu: sesja od 25 do 80% SOC w 15, 25 i 35°C.
%
%   Przy stałych nastawach wzmocnienie pętli maleje proporcjonalnie do rho,
%   więc regulator PI zwalnia w chłodnym punkcie pracy. Harmonogram GS
%   utrzymuje stałą pulsację odcięcia.
P = bms_params();
S = plot_style();
fprintf('\n=== E03: gain scheduling ===\n');

rhos = 4:0.5:20;
u0 = 0.3;
w = logspace(-5, -1, 400);
n = numel(rhos);
wc = zeros(n, 2); pm = wc; pole = wc; peak = wc; trec = wc;
Lmag = struct();
for i = 1:n
    rho = rhos(i);
    for g = 0:1
        R = thermal_loop(P, rho, g, w, u0, 1000);
        wc(i,g+1) = R.wc; pm(i,g+1) = R.pm;
        pole(i,g+1) = max(real(eig(R.Acl)));
        peak(i,g+1) = R.peak; trec(i,g+1) = R.t_rec;
        if any(abs(rho - [5 10 17]) < 1e-9)
            Lmag.(sprintf('r%d_g%d', rho, g)) = R.L;
        end
    end
end
T = table(rhos', wc(:,1), pm(:,1), pole(:,1), peak(:,1), trec(:,1), ...
          wc(:,2), pm(:,2), pole(:,2), peak(:,2), trec(:,2), ...
    'VariableNames', {'rho_K','PI_wc_rad_s','PI_PM_deg','PI_max_real_pole','PI_dTc_peak_K','PI_t_recover_s', ...
                      'GS_wc_rad_s','GS_PM_deg','GS_max_real_pole','GS_dTc_peak_K','GS_t_recover_s'});
save_csv(T, 'e03_gs_linear_analysis');

%% Charakterystyki częstotliwościowe
fig = figure('Position', [80 80 1300 430]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
cl = {S.red, S.orange, S.blue};
rr = [5 10 17];
nexttile; hold on
L = cell(3, 2);
for k = 1:3
    for g = 0:1
        L{k,g+1} = abs(Lmag.(sprintf('r%d_g%d', rr(k), g)));
    end
end
h = plot_pairs(w, L, rr, cl);
set(gca, 'XScale', 'log', 'YScale', 'log');
yline(1, 'k:', 'HandleVisibility', 'off');
xlabel('\omega [rad/s]'); ylabel('|L(j\omega)|');
legend(h, 'Location', 'southwest', 'NumColumns', 1);
text(1.5e-4, 250, sprintf('GS (10 i 17 K) oraz PI (17 K)\npokrywają się'), 'FontSize', 10);
title('Moduł transmitancji pętli otwartej');
nexttile; hold on
plot(rhos, 1e3*T.PI_wc_rad_s, '--', 'Color', S.purple);
plot(rhos, 1e3*T.GS_wc_rad_s, '-', 'Color', S.green);
xlabel('\rho = T_s - T_{chill} [K]'); ylabel('\omega_c [mrad/s]');
xlim([4 20]); legend('PI', 'GS', 'Location', 'southeast');
title('Pulsacja odcięcia');
nexttile; hold on
plot(rhos, T.PI_PM_deg, '--', 'Color', S.purple);
plot(rhos, T.GS_PM_deg, '-', 'Color', S.green);
xlim([4 20]); ylim([80 100]);
xlabel('\rho = T_s - T_{chill} [K]'); ylabel('Zapas fazy [°]');
legend('PI', 'GS', 'Location', 'southeast');
title('Zapas fazy');
save_fig(fig, 'e03_bode_gs');

%% Odpowiedź na zakłócenie
fig = figure('Position', [80 80 1200 450]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on
Y = cell(3, 2);
for k = 1:3
    for g = 0:1
        R = thermal_loop(P, rr(k), g, w, u0, 1000);
        Y{k,g+1} = R.y;
    end
end
h = plot_pairs(R.t/60, Y, rr, cl);
xlim([0 240]); xlabel('Czas [min]'); ylabel('\Delta T_c [K]');
legend(h, 'Location', 'northeast');
text(110, 0.95, sprintf('GS (10 i 17 K) oraz PI (17 K)\npokrywają się'), 'FontSize', 10);
title('Odpowiedź na skok strat cieplnych o 1 kW');
nexttile; hold on
plot(rhos, T.PI_t_recover_s/60, '--', 'Color', S.purple);
plot(rhos, T.GS_t_recover_s/60, '-', 'Color', S.green);
xlabel('\rho = T_s - T_{chill} [K]'); ylabel('Czas [min]');
legend('PI', 'GS', 'Location', 'northeast');
title('Czas powrotu do 10% wartości szczytowej');
save_fig(fig, 'e03_disturbance');

%% Porównanie nieliniowe z wykładu: sesja od 25 do 80% SOC
rows = {};
for Ta = [15 25 35]
    for s = {'CC', 'PI', 'GS', 'GS_SAFE'}
        r = simulate_session(P, strategy_config(P, s{1}), struct('Ta', Ta, 'drive_s', 0, 'soc_plug', 0.25));
        rows(end+1, :) = {s{1}, Ta, r.t_charge_min, r.Tc_max, r.E_TM_kWh}; %#ok<AGROW>
    end
end
N = cell2table(rows, 'VariableNames', {'strategy','Ta_C','t_charge_min','Tc_max_C','E_TM_kWh'});
save_csv(N, 'e03_lecture_comparison');
disp(N);

%% Przebiegi do wykładu: sesja od 25 do 80% SOC w 35°C i 25°C
o35 = struct('Ta', 35, 'drive_s', 0, 'soc_plug', 0.25);
o25 = struct('Ta', 25, 'drive_s', 0, 'soc_plug', 0.25);
names = {'CC', 'PI', 'GS', 'GS_SAFE', 'LIFE'};
fig = figure('Position', [80 80 1200 450]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on
for k = 1:numel(names)
    [~, lg] = simulate_session(P, strategy_config(P, names{k}), o35);
    h35(k) = plot(lg.t/60, lg.Tc, 'Color', S.col(names{k}), 'DisplayName', S.short(names{k})); %#ok<AGROW>
    L35.(names{k}) = lg;
end
% GS-SAFE przerywaną na wierzchu, bo długo pokrywa się z LIFE
set(h35(5), 'LineWidth', 3.5); set(h35(4), 'LineStyle', '--'); uistack(h35(4), 'top');
yline(P.T_lim, '--', 'limit 40°C', 'Color', S.red, 'HandleVisibility', 'off');
xlabel('Czas [min]'); ylabel('T_c [°C]'); legend(h35, 'Location', 'northwest');
title('Temperatura rdzenia, otoczenie 35°C');
nexttile; hold on
hL = plot(L35.LIFE.t/60, L35.LIFE.I, 'Color', S.blue, 'LineWidth', 3.5);
hS = plot(L35.GS_SAFE.t/60, L35.GS_SAFE.I, '--', 'Color', S.navy);
xlabel('Czas [min]'); ylabel('Prąd pakietu [A]'); ylim([0 320]);
legend([hS hL], 'CC, PI, GS, GS-SAFE (profil SOC)', 'LIFE (bez profilu SOC)', 'Location', 'southwest');
title('Prąd ładowania, otoczenie 35°C');
save_fig(fig, 'e03_lecture_session_35C');

fig = figure('Position', [80 80 800 450]); hold on
lab = cell(1, 2);
for k = 2:3
    [r, lg] = simulate_session(P, strategy_config(P, names{k}), o25);
    plot(lg.t/60, lg.u, 'Color', S.col(names{k}));
    lab{k-1} = sprintf('%s, T_{c,max} = %s°C', names{k}, num_pl(r.Tc_max, 2));
end
xlabel('Czas [min]'); ylabel('Sterowanie chłodzeniem u [-]'); ylim([0 1]);
legend(lab, 'Location', 'southeast');
title('Sygnał chłodzenia PI i GS, otoczenie 25°C');
save_fig(fig, 'e03_lecture_u_25C');
out.lin = T; out.nonlin = N;
end

function h = plot_pairs(x, Y, rr, cl)
% Krzywe PI (przerywane) i GS (ciągłe). GS 10 K, GS 17 K i PI 17 K się pokrywają:
% GS 10 K to szeroki pas pod spodem, PI 17 K to kółka na wierzchu.
h = gobjects(1, 6);
h(4) = plot(x, Y{2,2}, '-', 'Color', cl{2}, 'LineWidth', 7);
h(1) = plot(x, Y{1,1}, '--', 'Color', cl{1});
h(2) = plot(x, Y{1,2}, '-', 'Color', cl{1});
h(3) = plot(x, Y{2,1}, '--', 'Color', cl{2});
h(6) = plot(x, Y{3,2}, '-', 'Color', cl{3}, 'LineWidth', 2.5);
i = round(linspace(0.04, 0.96, 14)*numel(x));
h(5) = plot(x, Y{3,1}, 'o', 'Color', cl{3}, 'MarkerIndices', i, 'MarkerSize', 7, 'LineWidth', 1.5);
nm = {'PI', 'GS'};
for k = 1:6
    h(k).DisplayName = sprintf('%s, \\rho = %d K', nm{2 - mod(k, 2)}, rr(ceil(k/2)));
end
end
