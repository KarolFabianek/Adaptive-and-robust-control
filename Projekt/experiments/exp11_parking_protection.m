function T = exp11_parking_protection()
%EXP11_PARKING_PROTECTION  E11. Chłodzenie postojowe z energii baterii w gorącym klimacie.
P = bms_params();
S = plot_style();
fprintf('\n=== E11: ochrona baterii na postoju ===\n');
climates = {'opole', 'madryt', 'dubaj'};

%% Dobór progu chłodzenia
th = [99 38 36 34 32 30 28 26];
sw = zeros(numel(th), 4);
for k = 1:numel(th)
    Pk = P; Pk.T_off_max = th(k);
    [Tm, i] = simulate_lifetime(Pk, 'LIFE_PRO', 'dubaj');
    sw(k, :) = [100*i.SOH_10y, i.Tc_max_active, i.E_TM_kWh_year, 100*min(Tm.soc_mean)];
    fprintf('   próg %3d°C: SOH %.1f%%, Tc,max %.1f°C, energia %.0f kWh/rok\n', th(k), sw(k, 1:3));
end
W = array2table([th', sw], 'VariableNames', {'T_off_C','SOH_10y_pct','Tc_max_operation_C','E_thermal_kWh_per_year','soc_mean_min_pct'});
save_csv(W, 'e11_threshold_sweep');

%% Porównanie w trzech klimatach
rows = {};
for c = climates
    for s = {'LIFE_ADAPT', 'LIFE_PRO'}
        [Tm, i] = simulate_lifetime(P, s{1}, c{1});
        rows(end+1, :) = {c{1}, s{1}, 100*i.SOH_10y, i.Tc_max_active, i.Tc_max, ...
            sum(Tm.Tc_max_active > P.T_lim), i.E_TM_kWh_year, 100*i.soc_mean, 100*i.soc_ac_mean, i.lambda_mean}; %#ok<AGROW>
        if strcmp(c{1}, 'dubaj'), M.(s{1}) = Tm; end
    end
end
T = cell2table(rows, 'VariableNames', {'climate','strategy','SOH_10y_pct','Tc_max_operation_C','Tc_max_parking_C', ...
    'months_above_40C','E_thermal_kWh_per_year','soc_mean_pct','soc_ac_target_mean_pct','lambda_mean'});
save_csv(T, 'e11_parking_protection');
save_csv(M.LIFE_PRO, 'e05_monthly_dubaj_LIFE_PRO');
disp(T);

%% Doba lipcowa w Dubaju
C = climate_profile('dubaj');
doy = 6.5*365/12;
for s = {'LIFE_ADAPT', 'LIFE_PRO'}
    cfg = strategy_config(P, s{1}, 1);
    st = init_state(30, cfg.soc_ac, 0.9);
    for d = 1:3
        [st, ~, lg] = simulate_day(P, P, cfg, st, C, doy, false, 0, d == 3);
    end
    Day.(s{1}) = lg;
end

fig = figure('Position', [60 60 1300 800]);
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Ochrona baterii na postoju, Dubaj', 'FontWeight', 'bold', 'FontSize', 14);
nexttile; hold on
shade_interval([7.5 17], [20 45], S.grey);
text(12.25, 21.2, 'postój bez ładowarki', 'HorizontalAlignment', 'center', 'FontSize', 10, 'Color', S.grey*0.7);
plot(Day.LIFE_PRO(:,1)/3600, Day.LIFE_PRO(:,2), ':', 'Color', S.grey, 'DisplayName', 'otoczenie');
for s = {'LIFE_ADAPT', 'LIFE_PRO'}
    plot(Day.(s{1})(:,1)/3600, Day.(s{1})(:,6), 'Color', S.col(s{1}), 'DisplayName', S.short(s{1}));
end
yline(40, '--', '40°C', 'Color', S.red, 'HandleVisibility', 'off');
xlim([0 24]); ylim([20 45]); xticks(0:4:24);
xlabel('Godzina'); ylabel('Temperatura [°C]'); title('Temperatura rdzenia w lipcu');
legend('Location', 'northwest');
nexttile; hold on
shade_interval([7.5 17], [20 80], S.grey);
for s = {'LIFE_ADAPT', 'LIFE_PRO'}
    plot(Day.(s{1})(:,1)/3600, 100*Day.(s{1})(:,8), 'Color', S.col(s{1}), 'DisplayName', S.short(s{1}));
end
xlim([0 24]); ylim([20 80]); xticks(0:4:24);
xlabel('Godzina'); ylabel('SOC [%]'); title('Stan naładowania (chłodzenie postojowe zużywa energię)');
legend('Location', 'southeast');
nexttile; hold on
for s = {'LIFE_ADAPT', 'LIFE_PRO'}
    plot([0; M.(s{1}).t_years], 100*[1; M.(s{1}).SOH], 'Color', S.col(s{1}), 'DisplayName', S.short(s{1}));
end
tt = linspace(0, 10, 100)';
plot(tt, 100*soh_reference(P, tt), ':', 'Color', S.navy, 'DisplayName', 'trajektoria odniesienia');
yline(80, '--', '80%', 'Color', S.red, 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
xlabel('Czas eksploatacji [lata]'); ylabel('SOH [%]'); ylim([78 100]);
title('Stan zdrowia baterii'); legend('Location', 'northeast');
nexttile; hold on
k = th < 99;
plot(sw(k, 3), sw(k, 1), '-o', 'Color', S.col('LIFE_PRO'), 'MarkerFaceColor', S.col('LIFE_PRO'));
plot(sw(~k, 3), sw(~k, 1), 's', 'Color', S.col('LIFE_ADAPT'), 'MarkerFaceColor', S.col('LIFE_ADAPT'), 'MarkerSize', 9);
text(sw(k, 3), sw(k, 1) - 0.06, compose('   %d°C', th(k)'), 'FontSize', 10);
text(sw(~k, 3), sw(~k, 1) - 0.06, '   bez chłodzenia postojowego', 'FontSize', 10);
xlabel('Energia układu termicznego [kWh/rok]'); ylabel('SOH po 10 latach [%]');
xlim([400 560]); title('Dobór progu chłodzenia postojowego');
ylim([min(sw(:, 1)) - 0.3, max(sw(:, 1)) + 0.2]);
save_fig(fig, 'e11_parking_protection');
end

function shade_interval(x, y, c)
fill(x([1 2 2 1]), y([1 1 2 2]), c, 'FaceAlpha', 0.12, 'EdgeColor', 'none', 'HandleVisibility', 'off');
end
