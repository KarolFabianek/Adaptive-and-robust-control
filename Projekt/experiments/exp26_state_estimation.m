function T = exp26_state_estimation(N)
%EXP26_STATE_ESTIMATION  E26. Estymacja SOC filtrem Kalmana, symulacja i dane NASA B0005.
%
%   1. Jeden przejazd z typowymi błędami czujników: całkowanie prądu (CC),
%      klasyczny EKF i filtr adaptacyjny odporny EKF_AR (soc_ekf).
%   2. N losowych przypadków: błąd początkowy, przesunięcie i wzmocnienie
%      czujnika prądu, rezystancja, charakterystyka OCV, próbki odstające.
%   3. Pomiary NASA ogniwa B0005: 166 rozładowań w ciągu życia ogniwa.
%      Charakterystyka OCV i parametry pochodzą z jednego cyklu, a estymator
%      startuje z SOC zaniżonym o 20 p.p.
if nargin < 1, N = 100; end
P = bms_params(); S = plot_style();
fprintf('\n=== E26: estymacja SOC ===\n');
nm = {'całkowanie prądu', 'EKF', 'EKF-AR'}; cl = {S.grey, S.orange, S.blue};

%% 1. Przypadek przykładowy
o = struct('r_scale', 1.25, 'dOCV', 0, 'seed', 3, 'sensor', struct('e_soc', -0.15, 'off_I', 2, 'gain_I', 0.005, 'p_out', 0.01));
L = simulate_estimation(P, o);

%% 2. Losowe przypadki
rs = RandStream('mt19937ar', 'Seed', 26); q = 2*rand(rs, N, 7) - 1;
M = zeros(N, 3, 3); r_err = zeros(N, 1); b_err = r_err;
for i = 1:N
    oi = struct('Ta', 15 + 15*q(i, 1), 'r_scale', 1.05 + 0.25*q(i, 2), 'dOCV', 0.005*q(i, 3), 'seed', i, 'soc0', 0.8 + 0.1*q(i, 7), ...
        'sensor', struct('e_soc', 0.20*q(i, 4), 'off_I', 2*q(i, 5), 'gain_I', 0.01*q(i, 6), 'p_out', 0.01, 'seed', i));
    Li = simulate_estimation(P, oi);
    e = 100*(Li.soc_hat - Li.soc); w = Li.t > 600;
    for j = 1:3, M(i, j, :) = [sqrt(mean(e(w, j).^2)), max(abs(e(w, j))), abs(e(end, j))]; end
    r_err(i) = 100*(Li.r(end)/oi.r_scale - 1); b_err(i) = Li.b(end) - oi.sensor.off_I;
end
T = table({'CC'; 'EKF'; 'EKF_AR'}, mean(M(:,:,1))', max(M(:,:,1))', mean(M(:,:,2))', max(M(:,:,2))', mean(M(:,:,3))', ...
    'VariableNames', {'estimator', 'rmse_mean_pp', 'rmse_worst_pp', 'max_error_mean_pp', 'max_error_worst_pp', 'final_error_mean_pp'});
save_csv(T, 'e26_estimator_accuracy'); disp(T);
fprintf('   mnożnik rezystancji: błąd RMS %.1f%%, przesunięcie czujnika: błąd RMS %.2f A\n', rms(r_err), rms(b_err));
save_csv(table(N, rms(r_err), max(abs(r_err)), rms(b_err), max(abs(b_err)), 'VariableNames', ...
    {'N', 'r_rms_pct', 'r_worst_pct', 'offset_rms_A', 'offset_worst_A'}), 'e26_parameter_errors');

%% 3. Dane NASA
Z = nasa_soc_validation(P);
save_csv(Z.T, 'e26_nasa_cycles'); save_csv(Z.summary, 'e26_nasa_summary'); disp(Z.summary);

%% Wykres 1: symulacja
m = L.t/60; e = 100*(L.soc_hat - L.soc);
fig = figure('Position', [40 40 1480 800]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(m, L.I, 'Color', S.navy, 'LineWidth', 1); ylabel('Prąd pakietu [A]'); xlabel('Czas [min]');
title('Jazda, postój i szybkie ładowanie'); xlim([0 m(end)]);
nexttile; hold on
for j = 1:3, plot(m, 100*L.soc_hat(:, j), 'Color', cl{j}, 'DisplayName', nm{j}); end
plot(m, 100*L.soc, 'k--', 'LineWidth', 1.6, 'DisplayName', 'prawda');
ylabel('SOC [%]'); xlabel('Czas [min]'); title('Start z błędem −15 p.p.'); legend('Location', 'southwest'); xlim([0 m(end)]); ylim([25 90]);
nexttile; hold on
fill([m; flipud(m)], 200*[L.sd; -flipud(L.sd)], S.blue, 'FaceAlpha', 0.15, 'EdgeColor', 'none', 'DisplayName', '±2σ filtru EKF-AR');
for j = 2:3, plot(m, e(:, j), 'Color', cl{j}, 'DisplayName', nm{j}); end
ylim([-4 4]); xlim([0 m(end)]); ylabel('Błąd SOC [p.p.]'); xlabel('Czas [min]'); title('Błąd estymacji'); legend('Location', 'southwest');
nexttile; hold on
yline(o.r_scale, 'k--', 'LineWidth', 1.6); plot(m, L.r, 'Color', S.blue); ylim([0.95 1.4]); xlim([0 m(end)]);
ylabel('Mnożnik rezystancji r'); xlabel('Czas [min]'); title('Rezystancja większa o 25% niż w modelu');
nexttile; hold on
yline(o.sensor.off_I, 'k--', 'LineWidth', 1.6); plot(m, L.b, 'Color', S.blue); ylim([-1 3]); xlim([0 m(end)]);
ylabel('Przesunięcie czujnika [A]'); xlabel('Czas [min]'); title('Przesunięcie czujnika prądu +2 A');
nexttile; hold on
for j = 1:3
    x = sort(M(:, j, 1));
    patch(j + 0.3*[-1 1 1 -1], max(x(max(1, round(N*[0.05 0.05 0.95 0.95]))), 0.02), cl{j}, 'FaceAlpha', 0.35, 'EdgeColor', 'none');
    plot(j + [-0.3 0.3], median(x)*[1 1], 'Color', cl{j}, 'LineWidth', 3);
    plot(j, x(end), 'v', 'MarkerFaceColor', cl{j}, 'MarkerEdgeColor', cl{j});
    text(j + 0.34, median(x), num_pl(median(x), 2), 'FontSize', 11.5);
end
set(gca, 'YScale', 'log', 'XTick', 1:3, 'XTickLabel', nm); xlim([0.5 3.7]); ylim([0.02 40]);
ylabel('RMSE SOC po 10 min [p.p.]'); title(sprintf('%d losowych przypadków: mediana, 5-95%%, najgorszy', N));
save_fig(fig, 'e26_estymacja_soc');

%% Wykres 2: NASA
fig = figure('Position', [40 40 1480 800]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on
plot(100*Z.s, Z.vC, 'Color', S.red, 'DisplayName', 'ładowanie 1,5 A'); plot(100*Z.s, Z.vD, 'Color', S.navy, 'DisplayName', 'rozładowanie 2 A');
plot(100*Z.P.ocv_soc, Z.P.ocv_v, 'k--', 'DisplayName', 'OCV'); xlabel('SOC [%]'); ylabel('Napięcie [V]');
title('OCV z ładowania i rozładowania'); legend('Location', 'southeast'); ylim([2.6 4.3]);
for c = 1:2
    nexttile; hold on; X = Z.ex{c};
    for j = 1:3, plot(X.t/60, 100*X.soc_hat(:, j), 'Color', cl{j}, 'DisplayName', nm{j}); end
    plot(X.t/60, 100*X.soc, 'k--', 'LineWidth', 1.6, 'DisplayName', 'prawda');
    xlabel('Czas [min]'); ylabel('SOC [%]'); ylim([-2 102]); title(sprintf('B0005, rozładowanie nr %d', X.n));
    if c == 1, legend('Location', 'southwest'); end
end
nexttile; hold on
for j = 1:3, plot(Z.T.cycle, Z.T.(['rmse_' lower(Z.ty{j}) '_pp']), '.', 'Color', cl{j}, 'MarkerSize', 11, 'DisplayName', nm{j}); end
xlabel('Numer rozładowania'); ylabel('RMSE SOC po 5 min [p.p.]'); title('Błąd przez całe życie ogniwa'); legend('Location', 'north', 'Orientation', 'horizontal'); ylim([0 26]); xlim([0 170]);
nexttile; hold on
plot(Z.T.cycle, Z.T.r_hat, '.', 'Color', S.blue, 'MarkerSize', 11);
xlabel('Numer rozładowania'); ylabel('Mnożnik rezystancji r'); title('Rezystancja z filtru rośnie z wiekiem'); xlim([0 170]);
nexttile; hold on
x = 100*(1 - Z.T.SOH); plot(x, Z.T.r_hat, '.', 'Color', S.blue, 'MarkerSize', 11, 'DisplayName', 'B0005, filtr EKF-AR');
xx = [0 max(x)]; plot(xx, Z.fit(1)*(1 + Z.fit(2)*xx/100), 'Color', S.orange, 'DisplayName', ['nachylenie z danych ' num_pl(Z.fit(2), 1)]);
plot(xx, Z.fit(1)*(1 + P.gamma_R*xx/100), 'k--', 'DisplayName', ['model projektu ' num_pl(P.gamma_R, 1)]);
xlabel('Utrata pojemności [%]'); ylabel('Mnożnik rezystancji r'); title('Rezystancja i utrata pojemności'); legend('Location', 'northwest');
save_fig(fig, 'e26_nasa_soc');
end
