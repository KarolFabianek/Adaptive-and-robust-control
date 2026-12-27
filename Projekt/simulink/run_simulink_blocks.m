function T = run_simulink_blocks()
%RUN_SIMULINK_BLOCKS  E22. Model Simulink ze standardowych bloków i skrypt MATLAB.
%
%   Model btms_bloki.slx jest zbudowany wyłącznie ze standardowych bloków
%   (Integrator, Gain, Sum, Product, Lookup Table, Saturation, Switch).
%   Stan obiektu całkuje solver ode45 w czasie ciągłym, a skrypt MATLAB
%   liczy niejawną metodą Eulera z krokiem 1 s. Zgodność obu niezależnych
%   implementacji weryfikuje równania modelu, regulatorów i starzenia.
%
%   Osiem sesji od 20 do 80% SOC: cztery bez dojazdu (LIFE przy 0, 25
%   i 35°C, STD-90 przy 0°C) i cztery z 15 min jazdy autostradą do
%   ładowarki (LIFE przy -10, 0 i 35°C, STD-90 przy 0°C).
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

% Schematy po jednej symulacji, aby bloki Display pokazywały wyniki sesji
btms_blocks_params(0, 'LIFE', 1, 900);
sim(model);
try
    print(['-s' model], '-dpng', '-r200', fullfile(figdir, 'e22_simulink_bloki.png'));
    print(['-s' model '/Pakiet 96s50p'], '-dpng', '-r170', fullfile(figdir, 'e22_simulink_pakiet.png'));
    print(['-s' model '/Regulator temperatury GS-PI'], '-dpng', '-r170', fullfile(figdir, 'e22_simulink_regulator.png'));
    print(['-s' model '/Starzenie w sesji'], '-dpng', '-r170', fullfile(figdir, 'e22_simulink_starzenie.png'));
    disp('   wykresy: figures/e22_simulink_bloki.png, e22_simulink_pakiet.png, e22_simulink_regulator.png, e22_simulink_starzenie.png');
catch err
    fprintf('   schematu nie zapisano: %s\n', err.message);
end

cases = {'LIFE', 0, 0; 'LIFE', 25, 0; 'LIFE', 35, 0; 'STD_90', 0, 0; ...
         'LIFE', -10, 900; 'LIFE', 0, 900; 'LIFE', 35, 900; 'STD_90', 0, 900};
nc = size(cases, 1);
R = cell(0, 17); L = cell(nc, 2);
for c = 1:nc
    [st, Ta, drv] = cases{c, :};
    sb = btms_blocks_params(Ta, st, 1, drv);
    si = Simulink.SimulationInput(model);
    si = si.setVariable('P', P).setVariable('sb', sb);
    tic; so = sim(si); t_sim = toc;
    b.t = so.log_t - drv; b.Tc = so.log_Tc; b.Ts = so.log_Ts; b.I = so.log_I; b.phi = so.log_phi;
    b.soc = so.log_SOC; b.dQ = so.log_dQ;
    [r, lg] = simulate_session(P, strategy_config(P, st), struct('Ta', Ta, 'drive_s', drv, 'soc_plug', 0.20, 'dt', 1));
    ch = b.t >= 0;
    R(end+1, :) = {st, Ta, drv/60, b.t(end)/60, r.t_charge_min, max(b.Tc(ch)), r.Tc_max, ...
        1000*min(b.phi(ch & b.I > 1)), r.phi_min_mV, so.log_E(end), r.E_TM_kWh, so.log_Qpl(end), r.Q_pl_ppm, ...
        so.log_dQ(end), r.dQ_ppm, so.log_mode(end), t_sim}; %#ok<AGROW>
    L(c, :) = {b, lg};
    fprintf(['   %-6s %3d°C, dojazd %2d min: czas %5.2f i %5.2f min, Tc,max %5.2f i %5.2f°C, φ_min %6.1f i %6.1f mV, ' ...
        'litowanie %5.1f i %5.1f ppm, ΔQ %6.1f i %6.1f ppm (bloki i skrypt)\n'], st, Ta, drv/60, R{end, [4:9 12:15]});
end
T = cell2table(R, 'VariableNames', {'strategy','Ta_C','drive_min','t_charge_blocks_min','t_charge_matlab_min', ...
    'Tc_max_blocks_C','Tc_max_matlab_C','phi_min_blocks_mV','phi_min_matlab_mV', ...
    'E_TM_blocks_kWh','E_TM_matlab_kWh','Q_pl_blocks_ppm','Q_pl_matlab_ppm', ...
    'dQ_blocks_ppm','dQ_matlab_ppm','charging_flag_end','t_sim_s'});
save_csv(T, 'e22_simulink_blocks');
close_system(model, 0);
plot_sessions(S, cases, L);
plot_parity(S, T);
end

function plot_sessions(S, cases, L)
k = find(cell2mat(cases(:, 3)) > 0)';
cl = {S.purple, S.blue, S.red, S.orange};
fig = figure('Position', [60 60 1450 800]);
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Dojazd 15 min autostradą i ładowanie: Simulink z bloków (linia kolorowa) i skrypt MATLAB (czarna przerywana)', ...
    'FontWeight', 'bold', 'FontSize', 14);
yl = {'T_c [°C]', 'Prąd pakietu [A]', '\phi_{an} [mV]', 'SOC [%]'};
tt = {'Temperatura rdzenia', 'Prąd: rozładowanie w jeździe, ładowanie po podłączeniu', 'Potencjał anody w ładowaniu', 'Stan naładowania'};
ax = gobjects(1, 4);
for j = 1:4
    ax(j) = nexttile; hold on; ylabel(yl{j}); xlabel('Czas od podłączenia [min]'); title(tt{j});
end
for i = 1:numel(k)
    c = k(i);
    [b, lg] = L{c, :};
    nm = sprintf('%s, %d°C', S.short(cases{c, 1}), cases{c, 2});
    n = numel(lg.t) - 1;                     % ostatni krok skryptu to chwila osiągnięcia celu
    plot(ax(1), b.t/60, b.Tc, 'Color', cl{i}, 'LineWidth', 3, 'DisplayName', nm);
    plot(ax(1), lg.t(1:n)/60, lg.Tc(1:n), '--k', 'LineWidth', 1, 'HandleVisibility', 'off');
    plot(ax(2), b.t/60, b.I, 'Color', cl{i}, 'LineWidth', 3);
    plot(ax(2), lg.t(1:n)/60, lg.I(1:n), '--k', 'LineWidth', 1);
    chb = b.t >= 0; chm = lg.t(1:n) > 0;
    plot(ax(3), b.t(chb)/60, 1000*b.phi(chb), 'Color', cl{i}, 'LineWidth', 3);
    tm = lg.t(1:n); ph = lg.phi(1:n);
    plot(ax(3), tm(chm)/60, 1000*ph(chm), '--k', 'LineWidth', 1);
    plot(ax(4), b.t/60, 100*b.soc, 'Color', cl{i}, 'LineWidth', 3);
    plot(ax(4), lg.t(1:n)/60, 100*lg.soc(1:n), '--k', 'LineWidth', 1);
end
for j = [1 2 4]
    xl = [-15 0]; yy = ylim(ax(j));
    patch(ax(j), [xl fliplr(xl)], [yy(1) yy(1) yy(2) yy(2)], S.grey, 'FaceAlpha', 0.08, 'EdgeColor', 'none', ...
        'HandleVisibility', 'off');
    text(ax(j), -7.5, yy(2) - 0.06*diff(yy), 'dojazd', 'HorizontalAlignment', 'center', 'Color', S.grey, 'FontSize', 11);
    ylim(ax(j), yy); uistack(findobj(ax(j), 'Type', 'patch'), 'bottom');
end
yline(ax(1), 40, '--', 'limit 40°C', 'Color', S.red, 'LabelHorizontalAlignment', 'left', 'HandleVisibility', 'off');
ylim(ax(1), [-12 44]);
yline(ax(2), 0, ':', 'Color', S.grey);
yline(ax(3), 0, '--', 'próg litowania', 'Color', S.red, 'LabelHorizontalAlignment', 'right', 'LabelVerticalAlignment', 'bottom');
ylim(ax(3), [-40 160]);
legend(ax(1), 'Location', 'southeast');
save_fig(fig, 'e22_simulink_blocks');
end

function plot_parity(S, T)
fig = figure('Position', [60 60 1450 420]);
tl = tiledlayout(1, 4, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Zgodność implementacji: każdy punkt to jedna z 8 sesji, oś pozioma skrypt MATLAB, oś pionowa Simulink z bloków', ...
    'FontWeight', 'bold', 'FontSize', 13);
q = {'t_charge', 'Czas ładowania [min]', 2; 'Tc_max', 'T_{c,max} ładowania [°C]', 3; ...
     'phi_min', '\phi_{an,min} [mV]', 2; 'dQ', 'Utrata pojemności w sesji [ppm]', 2};
unit = {' min', ' K', ' mV', ' ppm'};
suf = {'_min', '_C', '_mV', '_ppm'};
drv = T.drive_min > 0;
for j = 1:4
    nexttile; hold on; axis square
    x = T.([q{j, 1} '_matlab' suf{j}]); y = T.([q{j, 1} '_blocks' suf{j}]);
    lo = min([x; y]); hi = max([x; y]); pad = 0.08*(hi - lo + eps);
    plot([lo - pad, hi + pad], [lo - pad, hi + pad], '-', 'Color', [0.8 0.8 0.8], 'LineWidth', 1, 'HandleVisibility', 'off');
    for i = 1:height(T)
        c = S.col(T.strategy{i});
        if drv(i), mk = 'o'; fc = c; else, mk = 's'; fc = 'w'; end
        plot(x(i), y(i), mk, 'MarkerSize', 9, 'MarkerEdgeColor', c, 'MarkerFaceColor', fc, 'LineWidth', 1.5, 'HandleVisibility', 'off');
    end
    xlim([lo - pad, hi + pad]); ylim([lo - pad, hi + pad]);
    xlabel('skrypt MATLAB'); ylabel('Simulink z bloków');
    d = max(abs(y - x));
    title({q{j, 2}, sprintf('największa różnica %s%s', num_pl(d, q{j, 3}), unit{j})}, 'FontWeight', 'bold');
end
h(1) = plot(nan, nan, 'o', 'MarkerFaceColor', S.blue, 'MarkerEdgeColor', S.blue, 'DisplayName', 'LIFE, z dojazdem');
h(2) = plot(nan, nan, 's', 'MarkerFaceColor', 'w', 'MarkerEdgeColor', S.blue, 'LineWidth', 1.5, 'DisplayName', 'LIFE, bez dojazdu');
h(3) = plot(nan, nan, 'o', 'MarkerFaceColor', S.orange, 'MarkerEdgeColor', S.orange, 'DisplayName', 'STD-90, z dojazdem');
h(4) = plot(nan, nan, 's', 'MarkerFaceColor', 'w', 'MarkerEdgeColor', S.orange, 'LineWidth', 1.5, 'DisplayName', 'STD-90, bez dojazdu');
lg = legend(h, 'Orientation', 'horizontal'); lg.Layout.Tile = 'south';
save_fig(fig, 'e22_simulink_zgodnosc');
end
