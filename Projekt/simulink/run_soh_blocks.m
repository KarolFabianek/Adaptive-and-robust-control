function T = run_soh_blocks()
%RUN_SOH_BLOCKS  E25. Pętla SOH przez 10 lat w Simulinku ze standardowych bloków.
%
%   1. Porównanie modelu btms_10_lat.slx ze skryptem simulate_lifetime
%      w trzech klimatach dla STD-90, LIFE-ADAPT i LIFE-PRO.
%   2. Odporność: starzenie od 0,7 do 1,3 wartości nominalnej i błąd
%      czujnika prądu od -3 do 3%, ze sprzężeniem od SOH i bez niego.
P = bms_params(); S = plot_style();
fprintf('\n=== E25: pętla SOH w Simulinku ze standardowych bloków ===\n');
here = fileparts(mfilename('fullpath')); model = 'btms_10_lat';
if ~exist(fullfile(here, [model '.slx']), 'file'), build_soh_blocks(model); end
load_system(fullfile(here, [model '.slx']));
figdir = fullfile(fileparts(here), 'figures');

%% 1. Bloki i skrypt
st = {'STD_90', 'LIFE_ADAPT', 'LIFE_PRO'}; cl = {'opole', 'madryt', 'dubaj'}; cn = {'Opole', 'Madryt', 'Dubaj'};
rows = {}; R = cell(3, 3);
for c = 1:3
    for s = 1:3
        soh_blocks_params(st{s}, cl{c}); so = sim(model);
        L = simulate_lifetime(P, st{s}, cl{c});
        lam = NaN; if ~strcmp(st{s}, 'STD_90'), lam = max(abs(so.log_lambda - L.lambda)); end
        rows(end+1, :) = {cl{c}, st{s}, 100*so.log_SOH(end), 100*L.SOH(end), 100*max(abs(so.log_SOH - L.SOH)), lam, ...
            sum(so.log_E)/P.years, sum(L.E_TM_kWh)/P.years, max(so.log_Tmax), max(L.Tc_max_active)}; %#ok<AGROW>
        R{c, s} = struct('t', so.log_t, 'SOH', so.log_SOH, 'lam', so.log_lambda, 'L', L);
    end
end
T = cell2table(rows, 'VariableNames', {'climate','strategy','SOH_blocks_pct','SOH_matlab_pct','max_dSOH_pp','max_dlambda', ...
    'E_blocks_kWh_year','E_matlab_kWh_year','Tc_max_blocks_C','Tc_max_matlab_C'});
save_csv(T, 'e25_simulink_10_lat'); disp(T);
sub = {'', 'e25_simulink_bloki'; '/Estymator RLS', 'e25_simulink_rls'; '/Regulator PI poziomu ochrony', 'e25_simulink_pi'; ...
    '/Starzenie', 'e25_simulink_starzenie'};
for k = 1:size(sub, 1)
    try
        print(['-s' model sub{k, 1}], '-dpng', '-r180', fullfile(figdir, [sub{k, 2} '.png']));
        fprintf('   wykres: figures/%s.png\n', sub{k, 2});
    catch err
        fprintf('   schematu nie zapisano: %s\n', err.message);
    end
end

%% 2. Odporność: ta sama bateria, błędny model starzenia albo błędny czujnik
age = 0.7:0.1:1.3; bi = -3:1:3; cfg = {'STD_90', 'LIFE', 'LIFE_ADAPT', 'LIFE_PRO'};
A = zeros(numel(age), 4); Bi = zeros(numel(bi), 4);
for s = 1:4
    for k = 1:numel(age), soh_blocks_params(cfg{s}, 'dubaj', age(k)); so = sim(model); A(k, s) = 100*so.log_SOH(end); end
    for k = 1:numel(bi), soh_blocks_params(cfg{s}, 'dubaj', 1, bi(k)/100); so = sim(model); Bi(k, s) = 100*so.log_SOH(end); end
end
save_csv(array2table([age', A], 'VariableNames', [{'aging_factor'}, cfg]), 'e25_aging_factor');
save_csv(array2table([bi', Bi], 'VariableNames', [{'current_bias_pct'}, cfg]), 'e25_current_bias');
disp([age', A]); disp([bi', Bi]);
close_system(model, 0);

%% Wykres
fig = figure('Position', [40 40 1480 820]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
for c = 1:3
    nexttile; hold on
    for s = 1:3
        r = R{c, s};
        plot(r.t, 100*r.SOH, 'Color', S.col(st{s}), 'LineWidth', 3.2, 'DisplayName', S.short(st{s}));
        plot(r.t, 100*r.L.SOH, 'k--', 'LineWidth', 0.9, 'HandleVisibility', 'off');
    end
    plot(nan, nan, 'k--', 'LineWidth', 0.9, 'DisplayName', 'skrypt MATLAB');
    yline(80, ':', 'Color', S.red, 'LineWidth', 1.4, 'HandleVisibility', 'off');
    ylim([65 100]); xlim([0 10]); xlabel('Lata'); ylabel('SOH [%]'); title([cn{c} ': Simulink i skrypt']); legend('Location', 'southwest');
end
nexttile; hold on
for s = 2:3
    plot(R{3, s}.t, R{3, s}.lam, 'Color', S.col(st{s}), 'LineWidth', 3.2, 'DisplayName', S.short(st{s}));
    plot(R{3, s}.t, R{3, s}.L.lambda, 'k--', 'LineWidth', 0.9, 'HandleVisibility', 'off');
end
plot(nan, nan, 'k--', 'LineWidth', 0.9, 'DisplayName', 'skrypt MATLAB');
ylim([0 1.05]); xlim([0 10]); xlabel('Lata'); ylabel('\lambda'); title('Dubaj: poziom ochrony'); legend('Location', 'southeast');
X = {age, A, 'Rzeczywiste starzenie względem modelu', 'Dubaj: błędny model starzenia'; bi, Bi, 'Błąd czujnika prądu [%]', 'Dubaj: błędny czujnik prądu'};
for k = 1:2
    nexttile; hold on
    for s = 1:4, plot(X{k, 1}, X{k, 2}(:, s), '-o', 'Color', S.col(cfg{s}), 'MarkerFaceColor', S.col(cfg{s}), 'MarkerSize', 5, 'DisplayName', S.short(cfg{s})); end
    yline(80, ':', 'Color', S.red, 'LineWidth', 1.4, 'HandleVisibility', 'off');
    xlabel(X{k, 3}); ylabel('SOH po 10 latach [%]'); title(X{k, 4}); ylim([55 90]); xlim(X{k, 1}([1 end])); legend('Location', 'southwest', 'NumColumns', 2);
end
save_fig(fig, 'e25_petla_soh');
end
