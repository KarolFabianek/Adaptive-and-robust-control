function out = exp20_climate_normals()
%EXP20_CLIMATE_NORMALS  E20. Model klimatu na tle norm klimatycznych 1991-2020.
%
%   1. Porównanie średnich miesięcznych i amplitudy dobowej modelu
%      sinusoidalnego z normami: Opole (IMGW-PIB), Madryt Retiro (AEMET),
%      Dubaj International Airport (NOAA).
%   2. Symulacja 10 lat z klimatem z norm zamiast sinusoidy dla STD-90,
%      LIFE-ADAPT i LIFE-PRO. Wynik pokazuje, jak błąd modelu klimatu
%      przenosi się na SOH i czy zmienia wnioski projektu.
P = bms_params();
S = plot_style();
fprintf('\n=== E20: model klimatu na tle norm 1991-2020 ===\n');
climates = {'opole', 'madryt', 'dubaj'};
strategies = {'STD_90', 'LIFE_ADAPT', 'LIFE_PRO'};
days = [31 28 31 30 31 30 31 31 30 31 30 31];
mid = cumsum(days) - days/2;

%% Średnie miesięczne
R = cell(0, 9);
for c = 1:3
    Cs = climate_profile(climates{c});
    N = Cs.normals;
    m_model = zeros(1, 12);
    d0 = [0 cumsum(days)];
    for mo = 1:12
        m_model(mo) = mean(climate_mean(Cs, d0(mo) + (0.5:1:days(mo))));
    end
    A_norm = (N.max - N.min)/2;
    e = m_model - N.mean;
    rmse = sqrt(mean(e.^2));
    R(end+1, :) = {climates{c}, N.src, mean(N.mean), mean(m_model), rmse, min(e), max(e), ...
        Cs.A_day, mean(A_norm)}; %#ok<AGROW>
    fprintf('   %-7s średnia roczna: normy %5.2f°C, model %5.2f°C, błąd średnich miesięcznych: RMSE %.2f K, od %+.1f do %+.1f K, amplituda dobowa: model %.1f K, normy %.1f K\n', ...
        climates{c}, mean(N.mean), mean(m_model), rmse, min(e), max(e), Cs.A_day, mean(A_norm));
end
T1 = cell2table(R, 'VariableNames', {'climate','source','T_mean_normals_C','T_mean_model_C', ...
    'monthly_RMSE_K','monthly_err_min_K','monthly_err_max_K','A_day_model_K','A_day_normals_mean_K'});
save_csv(T1, 'e20_climate_comparison');

%% 10 lat: sinusoida i normy
R = cell(0, 10);
for c = 1:3
    for s = 1:numel(strategies)
        [Ma, ia] = simulate_lifetime(P, strategies{s}, climate_profile(climates{c}));
        [Mb, ib] = simulate_lifetime(P, strategies{s}, climate_profile(climates{c}, 'normy'));
        R(end+1, :) = {climates{c}, strategies{s}, 100*ia.SOH_10y, 100*ib.SOH_10y, ...
            100*(ib.SOH_10y - ia.SOH_10y), ia.E_TM_kWh_year, ib.E_TM_kWh_year, ...
            max(Ma.Tc_max_active), max(Mb.Tc_max_active), mean(Mb.lambda) - mean(Ma.lambda)}; %#ok<AGROW>
        fprintf('   %-7s %-10s SOH po 10 latach: sinusoida %5.2f%%, normy %5.2f%% (%+.2f p.p.), energia BTMS %3.0f i %3.0f kWh/rok\n', ...
            climates{c}, strategies{s}, R{end, 3}, R{end, 4}, R{end, 5}, R{end, 6}, R{end, 7});
    end
end
T2 = cell2table(R, 'VariableNames', {'climate','strategy','SOH_10y_sinus_pct','SOH_10y_normals_pct', ...
    'diff_pp','E_thermal_sinus_kWh_per_year','E_thermal_normals_kWh_per_year', ...
    'Tc_max_operation_sinus_C','Tc_max_operation_normals_C','lambda_mean_diff'});
save_csv(T2, 'e20_lifetime_normals');

%% Wykres
fig = figure('Position', [60 60 1500 820]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
dd = 1:365;
for c = 1:3
    Cs = climate_profile(climates{c}); Cn = climate_profile(climates{c}, 'normy'); N = Cs.normals;
    nexttile; hold on
    [Tm, Ad] = climate_mean(Cs, dd);
    fill([dd fliplr(dd)], [Tm + Ad, fliplr(Tm - Ad)], S.blue, 'FaceAlpha', 0.12, 'EdgeColor', 'none', ...
        'DisplayName', 'model: zakres dobowy');
    plot(dd, Tm, '-', 'Color', S.blue, 'DisplayName', 'model: średnia dobowa');
    [Tn, ~] = climate_mean(Cn, dd);
    plot(dd, Tn, '--', 'Color', S.orange, 'DisplayName', 'normy: interpolacja');
    errorbar(mid, N.mean, N.mean - N.min, N.max - N.mean, 'o', 'Color', S.red, 'MarkerFaceColor', S.red, ...
        'MarkerSize', 5, 'LineWidth', 1.2, 'CapSize', 4, 'DisplayName', 'normy: średnia, min i max');
    xlim([0 365]); set(gca, 'XTick', mid, 'XTickLabel', {'I','II','III','IV','V','VI','VII','VIII','IX','X','XI','XII'});
    ylabel('Temperatura [°C]');
    title(sprintf('%s: %s', Cs.name, N.src), 'FontSize', 11);
    if c == 1
        lg = legend('Orientation', 'horizontal', 'FontSize', 10);
        lg.Layout.Tile = 'north';
    end
end
nexttile([1 3]); hold on
D = reshape(T2.diff_pp, numel(strategies), 3)';
b = bar(D, 'grouped');
cl = {S.col('STD_90'), S.col('LIFE_ADAPT'), S.col('LIFE_PRO')};
for s = 1:numel(strategies)
    b(s).FaceColor = cl{s}; b(s).DisplayName = S.short(strategies{s});
end
set(gca, 'XTick', 1:3, 'XTickLabel', {'Opole', 'Madryt', 'Dubaj'});
ylabel('SOH z norm minus SOH z sinusoidy [p.p.]'); yline(0, 'k-', 'HandleVisibility', 'off');
legend('Location', 'southwest');
title('Wpływ klimatu z norm 1991-2020 na SOH po 10 latach');
save_fig(fig, 'e20_climate_normals');

out.comparison = T1;
out.lifetime = T2;
ok = T2.SOH_10y_normals_pct(strcmp(T2.strategy, 'LIFE_PRO')) >= 80;
fprintf('   LIFE-PRO spełnia wymaganie 80%% z klimatem z norm we wszystkich klimatach: %s\n', tern(all(ok), 'tak', 'nie'));
end
