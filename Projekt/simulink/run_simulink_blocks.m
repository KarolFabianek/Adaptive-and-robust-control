function T = run_simulink_blocks()
%RUN_SIMULINK_BLOCKS  E22. Model Simulink ze standardowych bloków i skrypt MATLAB.
%
%   Model btms_bloki.slx jest zbudowany wyłącznie ze standardowych bloków
%   (Integrator, Gain, Sum, Product, Lookup Table, Saturation, Switch).
%   Stan obiektu całkuje solver ode45 w czasie ciągłym, a skrypt MATLAB
%   liczy niejawną metodą Eulera z krokiem 1 s. Zgodność obu niezależnych
%   implementacji weryfikuje równania modelu i regulatorów.
%
%   Sesje od 20 do 80% SOC bez dojazdu: LIFE przy 0, 25 i 35°C oraz
%   STD-90 przy 0°C.
P = bms_params();
S = plot_style();
fprintf('\n=== E22: model Simulink ze standardowych bloków ===\n');
here = fileparts(mfilename('fullpath'));
model = 'btms_bloki';
if ~exist(fullfile(here, [model '.slx']), 'file')
    build_btms_blocks(model);
end
load_system(fullfile(here, [model '.slx']));
figdir = fullfile(fileparts(here), 'figures');
try
    print(['-s' model], '-dpng', '-r200', fullfile(figdir, 'e22_simulink_bloki.png'));
    print(['-s' model '/Pakiet 96s50p'], '-dpng', '-r170', fullfile(figdir, 'e22_simulink_pakiet.png'));
    print(['-s' model '/Regulator temperatury GS-PI'], '-dpng', '-r170', fullfile(figdir, 'e22_simulink_regulator.png'));
    disp('   wykresy: figures/e22_simulink_bloki.png, e22_simulink_pakiet.png, e22_simulink_regulator.png');
catch err
    fprintf('   schematu nie zapisano: %s\n', err.message);
end

cases = {'LIFE', 0; 'LIFE', 25; 'LIFE', 35; 'STD_90', 0};
R = cell(0, 13); L = cell(size(cases, 1), 2);
for c = 1:size(cases, 1)
    [st, Ta] = cases{c, :};
    sb = btms_blocks_params(Ta, st);
    si = Simulink.SimulationInput(model);
    si = si.setVariable('P', P).setVariable('sb', sb);
    tic; so = sim(si); t_sim = toc;
    b.t = so.log_t; b.Tc = so.log_Tc; b.Ts = so.log_Ts; b.I = so.log_I; b.phi = so.log_phi; b.soc = so.log_SOC;
    [r, lg] = simulate_session(P, strategy_config(P, st), struct('Ta', Ta, 'drive_s', 0, 'soc_plug', 0.20, 'dt', 1));
    t_b = b.t(end)/60;
    phi_b = 1000*min(b.phi(b.I > 1));
    R(end+1, :) = {st, Ta, t_b, r.t_charge_min, max(b.Tc), r.Tc_max, phi_b, r.phi_min_mV, ...
        so.log_E(end), r.E_TM_kWh, so.log_Qpl(end), r.Q_pl_ppm, t_sim}; %#ok<AGROW>
    L(c, :) = {b, lg};
    fprintf('   %-6s %3d°C  czas %5.1f i %5.1f min, Tc,max %5.2f i %5.2f°C, φ_min %6.1f i %6.1f mV, energia %4.2f i %4.2f kWh, litowanie %5.1f i %5.1f ppm (bloki i skrypt)\n', ...
        st, Ta, R{end, 3:12});
end
T = cell2table(R, 'VariableNames', {'strategy','Ta_C','t_charge_blocks_min','t_charge_matlab_min', ...
    'Tc_max_blocks_C','Tc_max_matlab_C','phi_min_blocks_mV','phi_min_matlab_mV', ...
    'E_TM_blocks_kWh','E_TM_matlab_kWh','Q_pl_blocks_ppm','Q_pl_matlab_ppm','t_sim_s'});
save_csv(T, 'e22_simulink_blocks');
close_system(model, 0);

fig = figure('Position', [60 60 1450 760]);
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Model Simulink ze standardowych bloków (linia ciągła) i skrypt MATLAB (linia przerywana)', ...
    'FontWeight', 'bold', 'FontSize', 14);
cl = {S.blue, S.green, S.red, S.orange};
lab = cellfun(@(s, t) sprintf('%s, %d°C', S.short(s), t), cases(:, 1), cases(:, 2), 'UniformOutput', false);
ax = gobjects(1, 4);
yl = {'T_c [°C]', 'Prąd pakietu [A]', '\phi_{an} [mV]', 'SOC [%]'};
for k = 1:4, ax(k) = nexttile; hold on; ylabel(yl{k}); xlabel('Czas [min]'); end
for c = 1:size(cases, 1)
    [b, lg] = L{c, :};
    ch = lg.t > 0;
    plot(ax(1), b.t/60, b.Tc, 'Color', cl{c}, 'LineWidth', 3, 'DisplayName', lab{c});
    plot(ax(1), lg.t(ch)/60, lg.Tc(ch), '--', 'Color', 'k', 'LineWidth', 1, 'HandleVisibility', 'off');
    plot(ax(2), b.t/60, b.I, 'Color', cl{c}, 'LineWidth', 3);
    plot(ax(2), lg.t(ch)/60, lg.I(ch), '--', 'Color', 'k', 'LineWidth', 1);
    plot(ax(3), b.t/60, 1000*b.phi, 'Color', cl{c}, 'LineWidth', 3);
    plot(ax(3), lg.t(ch)/60, 1000*lg.phi(ch), '--', 'Color', 'k', 'LineWidth', 1);
    plot(ax(4), b.t/60, 100*b.soc, 'Color', cl{c}, 'LineWidth', 3);
    plot(ax(4), lg.t(ch)/60, 100*lg.soc(ch), '--', 'Color', 'k', 'LineWidth', 1);
end
yline(ax(3), 0, ':', 'Color', S.red);
legend(ax(1), 'Location', 'southeast');
title(ax(1), 'Temperatura rdzenia'); title(ax(2), 'Prąd ładowania');
title(ax(3), 'Potencjał anody'); title(ax(4), 'Stan naładowania');
save_fig(fig, 'e22_simulink_blocks');
end
