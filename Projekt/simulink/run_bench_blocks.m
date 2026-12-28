function T = run_bench_blocks()
%RUN_BENCH_BLOCKS  E24. Regulatory chłodzenia w Simulinku i w skrypcie MATLAB.
%
%   Model btms_regulatory.slx ma cztery podsystemy regulatorów ze
%   standardowych bloków i liczy w czasie ciągłym (ode45). Skrypt
%   simulate_bench korzysta z niejawnej metody Eulera z krokiem 1 s.
P = bms_params(); S = plot_style(); D = design_regulators(P); sc = bench_scenario();
fprintf('\n=== E24: regulatory w Simulinku ze standardowych bloków ===\n');
here = fileparts(mfilename('fullpath')); model = 'btms_regulatory';
if ~exist(fullfile(here, [model '.slx']), 'file'), build_bench_blocks(model); end
load_system(fullfile(here, [model '.slx']));
figdir = fullfile(fileparts(here), 'figures');
ct = S.reg.keys; nm = S.reg.short; cl = S.reg.col;
rows = cell(7, 6); R = cell(7, 2);
for c = 1:7
    bench_blocks_params(ct{c});
    so = sim(model);
    L = simulate_bench(P, D, ct{c}, sc, [1 1 1 1 1 15 0]);
    [t, i] = unique(so.log_t, 'last');
    Tb = interp1(t, so.log_Tc(i), sc.t); ub = interp1(t, so.log_u(i), sc.t);
    w = sc.t > 1200 & sc.t <= 5400;
    rows(c, :) = {ct{c}, max(abs(Tb(w) - 30)), max(abs(L.Tc(w) - 30)), max(abs(Tb - L.Tc)), sqrt(mean((ub - L.u).^2)), NaN};
    if c == 7, rows{c, 6} = max(abs(interp1(t, so.log_eta(i), sc.t) - L.eta)); eb = interp1(t, so.log_eta(i), sc.t); em = L.eta; end
    R(c, :) = {Tb, L.Tc};
end
T = cell2table(rows, 'VariableNames', {'controller','peak_blocks_K','peak_matlab_K','max_dTc_K','rms_du','max_d_eta'});
save_csv(T, 'e24_simulink_blocks'); disp(T);
sub = {'', 'e24_simulink_bloki'; '/Regulator adaptacyjny MRAC', 'e24_simulink_mrac'; '/Regulator LQI i H∞', 'e24_simulink_lqi'};
for k = 1:size(sub, 1)
    try
        print(['-s' model sub{k, 1}], '-dpng', '-r180', fullfile(figdir, [sub{k, 2} '.png']));
        fprintf('   wykres: figures/%s.png\n', sub{k, 2});
    catch err
        fprintf('   schematu nie zapisano: %s\n', err.message);
    end
end
close_system(model, 0);

fig = figure('Position', [60 60 1450 430]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile([1 2]); hold on
for c = 1:7
    plot(sc.t/60, R{c, 1}, 'Color', cl{c}, 'LineWidth', 3, 'DisplayName', nm{c});
    plot(sc.t/60, R{c, 2}, 'k--', 'LineWidth', 0.9, 'HandleVisibility', 'off');
end
plot(nan, nan, 'k--', 'LineWidth', 0.9, 'DisplayName', 'skrypt MATLAB');
xlim([0 180]); ylim([26.3 34.3]); xlabel('Czas [min]'); ylabel('T_c [°C]'); legend('Location', 'eastoutside');
title(sprintf('Simulink z bloków i skrypt: największa różnica T_c %s K', num_pl(max(T.max_dTc_K), 3)));
nexttile; hold on
plot(sc.t/60, 100*eb, 'Color', S.red, 'LineWidth', 3, 'DisplayName', 'Simulink'); plot(sc.t/60, 100*em, 'k--', 'LineWidth', 0.9, 'DisplayName', 'skrypt MATLAB');
xlim([0 180]); ylim([50 120]); xlabel('Czas [min]'); ylabel('Estymata sprawności chłodzenia [%]'); title('MRAC: adaptacja'); legend('Location', 'southwest');
save_fig(fig, 'e24_simulink_zgodnosc');
end
