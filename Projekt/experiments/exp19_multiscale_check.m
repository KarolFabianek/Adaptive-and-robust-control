function T = exp19_multiscale_check()
%EXP19_MULTISCALE_CHECK  E19. Weryfikacja metody wieloskalowej.
%
%   Symulacja 10 lat (E05) liczy w każdym miesiącu tylko dwie doby
%   reprezentatywne: dzień roboczy i dzień w trasie, oba w połowie miesiąca.
%   Tutaj ten sam układ liczony jest dzień po dniu (opts.daily): 3652 doby
%   z temperaturą otoczenia danego dnia i stanem przenoszonym z doby na dobę.
%   Różnica wyników jest błędem metody wieloskalowej.
P = bms_params();
S = plot_style();
fprintf('\n=== E19: weryfikacja metody wieloskalowej ===\n');

climates = {'opole', 'madryt', 'dubaj'};
strategies = {'STD_90', 'LIFE_ADAPT', 'LIFE_PRO'};
rows = {};
for c = climates
    for s = strategies
        tic; [Tr, ir] = simulate_lifetime(P, s{1}, c{1}); tr = toc;
        tic; [Td, id] = simulate_lifetime(P, s{1}, c{1}, struct('daily', true)); td = toc;
        rows(end+1, :) = {c{1}, s{1}, 100*ir.SOH_10y, 100*id.SOH_10y, 100*(id.SOH_10y - ir.SOH_10y), ...
            ir.E_TM_kWh_year, id.E_TM_kWh_year, ir.Tc_max_active, id.Tc_max_active, ...
            ir.lambda_mean, id.lambda_mean, tr, td}; %#ok<AGROW>
        Tr_all.(c{1}).(s{1}) = Tr; Td_all.(c{1}).(s{1}) = Td;
        fprintf('   %-7s %-10s SOH po 10 latach: doby reprezentatywne %.2f%%, każdy dzień %.2f%% (%.0f s zamiast %.0f s)\n', ...
            c{1}, s{1}, 100*ir.SOH_10y, 100*id.SOH_10y, td, tr);
    end
end
T = cell2table(rows, 'VariableNames', {'climate','strategy','SOH_10y_representative_pct','SOH_10y_daily_pct', ...
    'difference_pp','E_thermal_representative_kWh','E_thermal_daily_kWh','Tc_max_operation_representative_C', ...
    'Tc_max_operation_daily_C','lambda_mean_representative','lambda_mean_daily','time_representative_s','time_daily_s'});
save_csv(T, 'e19_multiscale_check');
fprintf('   największa różnica SOH: %.2f p.p., obliczenia dzień po dniu trwają %.0f razy dłużej\n', ...
    max(abs(T.difference_pp)), sum(T.time_daily_s)/sum(T.time_representative_s));

%% Wykres
fig = figure('Position', [60 60 1300 800]);
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Metoda wieloskalowa: doby reprezentatywne i symulacja każdego dnia', 'FontWeight', 'bold', 'FontSize', 14);

nexttile; hold on
for s = strategies
    Tr = Tr_all.dubaj.(s{1}); Td = Td_all.dubaj.(s{1});
    plot(Td.t_years, 100*Td.SOH, 'Color', S.col(s{1}), 'LineWidth', 3.5, 'DisplayName', [S.short(s{1}) ', każdy dzień']);
    plot(Tr.t_years, 100*Tr.SOH, '--', 'Color', 'k', 'LineWidth', 1.2, 'HandleVisibility', 'off');
end
plot(NaN, NaN, '--k', 'LineWidth', 1.2, 'DisplayName', 'doby reprezentatywne');
yline(80, '--', '80%', 'Color', S.red, 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
xlabel('Czas eksploatacji [lata]'); ylabel('SOH [%]'); title('Dubaj'); legend('Location', 'northeast');

nexttile; hold on
Tr = Tr_all.dubaj.LIFE_ADAPT; Td = Td_all.dubaj.LIFE_ADAPT;
plot(Td.t_years, Td.lambda, 'Color', S.green, 'LineWidth', 3.5, 'DisplayName', 'każdy dzień');
plot(Tr.t_years, Tr.lambda, '--k', 'LineWidth', 1.2, 'DisplayName', 'doby reprezentatywne');
ylim([-0.05 1.05]); xlabel('Czas eksploatacji [lata]'); ylabel('\lambda [-]');
title('Dubaj, LIFE-ADAPT: poziom ochrony'); legend('Location', 'southeast');

nexttile
D = reshape(T.difference_pp, numel(strategies), numel(climates))';
b = bar(D, 0.8);
for j = 1:numel(strategies), b(j).FaceColor = S.col(strategies{j}); end
xticklabels({'Opole', 'Madryt', 'Dubaj'}); ylabel('Różnica SOH po 10 latach [p.p.]');
title('Każdy dzień minus doby reprezentatywne');
legend(cellfun(@(s) S.short(s), strategies, 'UniformOutput', false), 'Location', 'southwest');

nexttile
E = [T.E_thermal_representative_kWh, T.E_thermal_daily_kWh];
b = bar(E(end-2:end, :), 0.7);
b(1).FaceColor = S.grey; b(2).FaceColor = S.blue;
xticklabels(cellfun(@(s) S.short(s), strategies, 'UniformOutput', false));
ylabel('Energia układu termicznego [kWh/rok]'); title('Dubaj: energia układu termicznego');
legend({'doby reprezentatywne', 'każdy dzień'}, 'Location', 'northwest');
save_fig(fig, 'e19_multiscale_check');
end
