function T = exp17_aging_literature()
%EXP17_AGING_LITERATURE  E17. Model starzenia na tle literatury i danych flotowych.
%
%   1. Starzenie kalendarzowe po 10 latach w funkcji temperatury i SOC na tle
%      modelu Schmalstiega i in. (2014): alpha = (7,543 U - 23,75)*1e6*exp(-6976/T),
%      Q = alpha t^0,75, t w dniach. Linia przerywana pokazuje poprzednią
%      wersję modelu, w której czynniki stresu przyspieszały czas zastępczy
%      bez wykładnika 1/z.
%   2. Roczna utrata pojemności typowego BMS na tle danych Geotab
%      (1,8% rocznie dla 10 000 pojazdów, 2,3% rocznie w aktualizacji).
%   3. Wariant pesymistyczny: starzenie kalendarzowe jak w źródle (k_cal/0,62).
P = bms_params();
S = plot_style();
fprintf('\n=== E17: model starzenia na tle literatury ===\n');
days = 3650;
schm = @(T, U) (P.cal_a*U - P.cal_b)*1e6*exp(-6976/(T + 273.15))*days^0.75;
scale = 0.09/schm(25, ocv_nmc(P, 0.5));

%% Starzenie kalendarzowe w funkcji temperatury i SOC
Tv = 0:2.5:50;
socv = 0.1:0.05:1;
qT = zeros(numel(Tv), 4); qS = zeros(numel(socv), 3);
for i = 1:numel(Tv)
    U = ocv_nmc(P, 0.5);
    qT(i, :) = 100*[calendar_loss(P, Tv(i), 0.5, days, false), schm(Tv(i), U), ...
        scale*schm(Tv(i), U), calendar_loss(P, Tv(i), 0.5, days, true)];
end
for i = 1:numel(socv)
    U = ocv_nmc(P, socv(i));
    qS(i, :) = 100*[calendar_loss(P, 25, socv(i), days, false), schm(25, U), scale*schm(25, U)];
end
C = array2table([Tv' qT], 'VariableNames', {'T_C','model_pct','Schmalstieg_pct','Schmalstieg_scaled_pct','previous_model_pct'});
save_csv(C, 'e17_calendar_vs_temperature');

%% Roczna utrata pojemności typowego BMS na tle danych flotowych
E5 = readtable(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'results', 'e05_lifetime_summary.csv'));
climates = {'opole', 'madryt', 'dubaj'};
std_keys = {'STD_100', 'STD_90'};
F = zeros(numel(climates), numel(std_keys));
for c = 1:numel(climates)
    for s = 1:numel(std_keys)
        r = E5(strcmp(E5.climate, climates{c}) & strcmp(E5.strategy, std_keys{s}), :);
        F(c, s) = (100 - r.SOH_10y_pct)/10;
    end
end
G = array2table([string(climates') F], 'VariableNames', {'climate','STD_100_pct_per_year','STD_90_pct_per_year'});
save_csv(G, 'e17_fleet_comparison');

%% Wariant pesymistyczny
Pp = P; Pp.k_cal = P.k_cal/scale;
keys = {'STD_90', 'LIFE_ADAPT', 'LIFE_PRO'};
rows = {};
for c = {'madryt', 'dubaj'}
    for s = keys
        [~, i0] = simulate_lifetime(P, s{1}, c{1});
        [~, i1] = simulate_lifetime(Pp, s{1}, c{1}, [], P);
        rows(end+1, :) = {c{1}, s{1}, 100*i0.SOH_10y, 100*i1.SOH_10y, i1.lambda_mean}; %#ok<AGROW>
        fprintf('   %-7s %-10s SOH %.1f%%, wariant pesymistyczny %.1f%%\n', c{1}, s{1}, 100*i0.SOH_10y, 100*i1.SOH_10y);
    end
end
T = cell2table(rows, 'VariableNames', {'climate','strategy','SOH_10y_pct','SOH_10y_pessimistic_pct','lambda_mean_pessimistic'});
save_csv(T, 'e17_pessimistic_aging');
disp(T);

%% Wykres
fig = figure('Position', [60 60 1300 800]);
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Model starzenia na tle literatury i danych flotowych', 'FontWeight', 'bold', 'FontSize', 14);
nexttile; hold on
plot(Tv, qT(:, 2), 'Color', S.grey, 'DisplayName', 'Schmalstieg i in. 2014');
plot(Tv, qT(:, 1), 'Color', S.blue, 'DisplayName', 'model projektu, 0,62 wartości źródłowej');
plot(Tv, qT(:, 4), ':', 'Color', S.red, 'DisplayName', 'poprzednia wersja modelu');
xlabel('Temperatura postoju [°C]'); ylabel('Utrata pojemności po 10 latach [%]');
title('Starzenie kalendarzowe, SOC 50%'); legend('Location', 'northwest'); ylim([0 10*ceil(max(qT(:))/10)]);

nexttile; hold on
plot(100*socv, qS(:, 2), 'Color', S.grey, 'DisplayName', 'Schmalstieg i in. 2014');
plot(100*socv, qS(:, 1), 'Color', S.blue, 'DisplayName', 'model projektu, 0,62 wartości źródłowej');
xlabel('SOC postoju [%]'); ylabel('Utrata pojemności po 10 latach [%]');
title('Starzenie kalendarzowe, 25°C'); legend('Location', 'northwest'); ylim([0 30]);

nexttile; hold on
patch([0.5 3.5 3.5 0.5], [1.8 1.8 2.3 2.3], S.green, 'FaceAlpha', 0.15, 'EdgeColor', 'none', ...
    'DisplayName', 'Geotab: 1,8 do 2,3% rocznie');
b = bar(1:3, F, 0.7);
for s = 1:numel(std_keys)
    b(s).FaceColor = S.col(std_keys{s}); b(s).DisplayName = S.short(std_keys{s});
end
set(gca, 'XTick', 1:3, 'XTickLabel', cellfun(@(c) climate_profile(c).name, climates, 'UniformOutput', false));
ylabel('Utrata pojemności [% na rok]'); title('Typowy BMS na tle danych flotowych');
legend('Location', 'northwest');

nexttile; hold on
X = reshape(T.SOH_10y_pct, numel(keys), [])';
Y = reshape(T.SOH_10y_pessimistic_pct, numel(keys), [])';
b = bar(1:2, [X Y], 0.85);
for s = 1:numel(keys)
    b(s).FaceColor = S.col(keys{s}); b(s).DisplayName = S.short(keys{s});
    b(s + 3).FaceColor = S.col(keys{s}); b(s + 3).FaceAlpha = 0.45; b(s + 3).HandleVisibility = 'off';
end
yline(80, '--', '80%', 'Color', S.red, 'HandleVisibility', 'off');
low = 10*floor((min([X(:); Y(:)]) - 5)/10);
for s = 1:numel(b)
    c = 'w'; if s > numel(keys), c = 'k'; end
    text(b(s).XEndPoints, repmat(low + 3, size(b(s).XEndPoints)), arrayfun(@(v) num_pl(v, 1), b(s).YData, 'UniformOutput', false), ...
        'HorizontalAlignment', 'center', 'FontSize', 9, 'FontWeight', 'bold', 'Color', c);
end
set(gca, 'XTick', 1:2, 'XTickLabel', {'Madryt', 'Dubaj'}); ylim([low 100]);
ylabel(sprintf('SOH po 10 latach [%%], oś od %d%%', low)); title('Model projektu (pełne) i starzenie jak w źródle (jasne)');
legend('Location', 'north', 'Orientation', 'horizontal');
save_fig(fig, 'e17_aging_literature');
end

function q = calendar_loss(P, T, soc, days, previous)
% Utrata kalendarzowa po stałym postoju. previous = true odtwarza poprzednią
% wersję modelu: wykładnik Arrheniusa 55 kJ/mol i napięcia 1,79 1/V na czasie zastępczym.
if previous
    TK = T + 273.15; TrK = P.T_ref_aging + 273.15;
    f = exp(-55e3/P.Rgas*(1/TK - 1/TrK))*exp(1.79*(ocv_nmc(P, soc) - ocv_nmc(P, 0.5)));
    q = P.k_cal*(days*f)^P.z_cal;
else
    s = aging_stress(P, T, soc, 0, 0, days*86400);
    q = P.k_cal*s(1)^P.z_cal;
end
end
