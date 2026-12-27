function T = exp16_soh_estimation()
%EXP16_SOH_ESTIMATION  E16. Pomiar pojemności w BMS i jego wpływ na pętlę SOH.
%
%   Pętla SOH (E05) dostaje miesięczny pomiar pojemności. Tutaj pomiar
%   powstaje jak w BMS: z ładunku zliczonego czujnikiem prądu i z dwóch
%   odczytów OCV po postoju (capacity_estimator).
%   Część 1: błąd pomiaru w funkcji szerokości okna SOC i dokładności napięcia.
%   Część 2: 10 lat LIFE-ADAPT w Dubaju przy błędzie wzmocnienia czujnika prądu.
P = bms_params();
S = plot_style();
fprintf('\n=== E16: pomiar pojemności w BMS ===\n');

%% Część 1: dokładność pomiaru
rs = RandStream('mt19937ar', 'Seed', 16);
dsoc = [0.2 0.3 0.4 0.5 0.6 0.7];
sigU = [0.002 0.005 0.010];
n_mc = 2000;
err = zeros(numel(dsoc), numel(sigU));
rows = {};
for i = 1:numel(dsoc)
    for j = 1:numel(sigU)
        sn = P.sensor; sn.soc1 = 0.8 - dsoc(i); sn.soc2 = 0.8; sn.sigma_U = sigU(j);
        e = arrayfun(@(k) capacity_estimator(P, 1, rs, sn) - 1, 1:n_mc);
        err(i, j) = 100*std(e);
        rows(end+1, :) = {dsoc(i), 1000*sigU(j), 100*mean(e), err(i, j)}; %#ok<AGROW>
    end
end
A = cell2table(rows, 'VariableNames', {'dSOC','sigma_U_mV','mean_error_pct','std_error_pct'});
save_csv(A, 'e16_estimator_accuracy');

%% Część 2: błąd czujnika prądu w pętli SOH
bias = [-0.02 -0.01 0 0.01 0.02];
rows = {};
L = cell(1, numel(bias) + 1);
[L{1}, i0] = simulate_lifetime(P, 'LIFE_ADAPT', 'dubaj');
rows(end+1, :) = {'idealny', NaN, 100*i0.SOH_10y, 100*L{1}.SOH_hat(end), i0.lambda_mean, i0.E_TM_kWh_year};
for k = 1:numel(bias)
    sn = P.sensor; sn.bias_I = bias(k);
    [L{k+1}, ik] = simulate_lifetime(P, 'LIFE_ADAPT', 'dubaj', struct('sensor', sn));
    rows(end+1, :) = {'BMS', 100*bias(k), 100*ik.SOH_10y, 100*L{k+1}.SOH_hat(end), ik.lambda_mean, ik.E_TM_kWh_year}; %#ok<AGROW>
    fprintf('   błąd czujnika prądu %+3.0f%%: SOH po 10 latach %.1f%%\n', 100*bias(k), 100*ik.SOH_10y);
end
T = cell2table(rows, 'VariableNames', {'measurement','current_gain_error_pct','SOH_10y_pct', ...
    'SOH_estimate_10y_pct','lambda_mean','E_thermal_kWh_per_year'});
save_csv(T, 'e16_sensor_bias');
disp(T);

%% Wykres
fig = figure('Position', [60 60 1300 800]);
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Pomiar pojemności w BMS i pętla SOH, Dubaj', 'FontWeight', 'bold', 'FontSize', 14);
nexttile; hold on
cs = {S.green, S.blue, S.red};
for j = 1:numel(sigU)
    plot(100*dsoc, err(:, j), '-o', 'Color', cs{j}, 'MarkerFaceColor', cs{j}, ...
        'DisplayName', sprintf('napięcie \\pm%d mV', round(1000*sigU(j))));
end
xlabel('Szerokość okna SOC [p.p.]'); ylabel('Odchylenie pomiaru SOH [p.p.]');
title(sprintf('Dokładność pomiaru, %d okien w miesiącu', P.sensor.n_win)); legend('Location', 'northeast');

nexttile; hold on
cb = [S.purple; S.blue; S.navy; S.orange; S.red];
h = gobjects(1, numel(bias) + 1);
for k = 1:numel(bias)
    h(k+1) = plot(L{k+1}.t_years, 100*L{k+1}.SOH, 'Color', cb(k, :), 'DisplayName', sprintf('czujnik prądu %s%%', signed_int(100*bias(k))));
end
h(1) = plot(L{1}.t_years, 100*L{1}.SOH, 'k--', 'LineWidth', 2, 'DisplayName', 'pomiar idealny');
yline(80, '--', '80%', 'Color', S.red, 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
xlabel('Czas eksploatacji [lata]'); ylabel('Rzeczywisty SOH [%]'); title('Stan zdrowia baterii');
legend(h, 'Location', 'northeast');

nexttile; hold on
for k = 1:numel(bias)
    plot(L{k+1}.t_years, L{k+1}.lambda, 'Color', cb(k, :));
end
plot(L{1}.t_years, L{1}.lambda, 'k--', 'LineWidth', 2);
ylim([-0.05 1.05]); xlabel('Czas eksploatacji [lata]'); ylabel('\lambda [-]'); title('Poziom ochrony');

nexttile; hold on
v = T.SOH_10y_pct(2:end);
b = bar(100*bias, v, 0.6, 'FaceColor', 'flat');
b.CData = cb;
yline(80, '--', '80%', 'Color', S.red, 'LabelHorizontalAlignment', 'left');
yline(T.SOH_10y_pct(1), ':', 'pomiar idealny', 'Color', 'k', 'LabelHorizontalAlignment', 'left');
text(100*bias, repmat(78.5, size(v')), arrayfun(@(x) [num_pl(x, 1) '%'], v, 'UniformOutput', false), ...
    'HorizontalAlignment', 'center', 'Color', 'w', 'FontWeight', 'bold');
xlim([-3.8 2.6]); ylim([78 max(v) + 0.5]); xticks(100*bias);
xlabel('Błąd wzmocnienia czujnika prądu [%]'); ylabel('SOH po 10 latach [%], oś od 78%');
title('Rzeczywisty SOH po 10 latach');
save_fig(fig, 'e16_soh_estimation');
end

function s = signed_int(x)
if x == 0
    s = '0';
else
    s = sprintf('%+d', round(x));
end
end
