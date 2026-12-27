function M = make_requirements()
%MAKE_REQUIREMENTS  Macierz spełnienia wymagań: strategie, klimaty i cztery kryteria.
%
%   M = make_requirements() czyta wyniki E05, E11 i E13 z folderu results
%   i rysuje figures/macierz_wymagan.png. Tabela trafia do
%   results/requirements_matrix.csv.
%
%   Kryteria (po 10 latach symulacji):
%     W1  SOH ≥ 80%
%     W2  czas do spadku SOH do 80% ≥ 10 lat
%     W3  utrata pojemności z litowania poniżej 0,05 p.p. (ładowanie chroni anodę)
%     W4  najwyższa temperatura rdzenia w pracy i na postoju < 40°C

S = plot_style();
P = bms_params();
root = fileparts(fileparts(mfilename('fullpath')));
read_result = @(n) readtable(fullfile(root, 'results', [n '.csv']), 'TextType', 'char');
E5 = read_result('e05_lifetime_summary'); E13 = read_result('e13_service_life');
key = {'STD_100','STD_90','LIFE','LIFE_ADAPT','LIFE_PRO'};
clim = {'opole','madryt','dubaj'}; clim_pl = {'Opole','Madryt','Dubaj'};
req = {'W1. SOH po 10 latach', 'W2. Lata do 80% SOH', 'W3. Strata z litowania', 'W4. T_{c,max} w pracy i na postoju'};
sel = @(T, c, s) T(strcmp(T.climate, c) & strcmp(T.strategy, s), :);

nS = numel(key); nC = numel(clim);
V = zeros(nS, 4*nC); OK = false(nS, 4*nC); txt = cell(nS, 4*nC);
rows = cell(0, 7);
for s = 1:nS
    for c = 1:nC
        a = sel(E5, clim{c}, key{s}); b = sel(E13, clim{c}, key{s});
        v = [a.SOH_10y_pct, b.years_to_80pct, a.loss_plating_pct, a.Tc_max_incl_parking_C];
        ok = [v(1) >= 100*P.SOH_EOL, v(2) >= 10, v(3) < 0.05, v(4) < P.T_lim];
        t = {[num_pl(v(1), 1) '%'], num_pl(v(2), 1), [num_pl(v(3), 2) ' p.p.'], [num_pl(v(4), 1) '°C']};
        if b.beyond_horizon, t{2} = '> 25'; end
        for r = 1:4
            j = (r - 1)*nC + c;
            V(s, j) = v(r); OK(s, j) = ok(r); txt{s, j} = t{r};
        end
        rows(end+1, :) = {clim{c}, key{s}, v(1), v(2), v(3), v(4), all(ok)}; %#ok<AGROW>
    end
end
M = cell2table(rows, 'VariableNames', {'climate','strategy','SOH_10y_pct','years_to_80pct', ...
    'loss_plating_pct','Tc_max_incl_parking_C','all_met'});
M.W1 = M.SOH_10y_pct >= 100*P.SOH_EOL; M.W2 = M.years_to_80pct >= 10;
M.W3 = M.loss_plating_pct < 0.05; M.W4 = M.Tc_max_incl_parking_C < P.T_lim;
save_csv(M, 'requirements_matrix');

%% Rysunek
fig = figure('Position', [40 40 1600 720], 'Color', 'w');
ax = axes(fig, 'Position', [0.15 0.05 0.79 0.66]); hold(ax, 'on'); axis(ax, 'off');
nx = 4*nC + 1; gap = 0.25;
xpos = @(j) j + gap*floor((j - 1)/nC);
xlim(ax, [0.5, xpos(nx) + 0.55]); ylim(ax, [0.5, nS + 0.5]); set(ax, 'YDir', 'reverse');
g_ok = [0.84 0.93 0.86]; g_bad = [0.98 0.84 0.82];
for s = 1:nS
    for j = 1:4*nC
        if OK(s, j), fc = g_ok; mk = '✓'; tc = [0.10 0.42 0.20]; else, fc = g_bad; mk = '✗'; tc = [0.70 0.12 0.10]; end
        rectangle(ax, 'Position', [xpos(j) - 0.47, s - 0.45, 0.94, 0.90], 'Curvature', 0.12, ...
            'FaceColor', fc, 'EdgeColor', 'w', 'LineWidth', 2);
        text(ax, xpos(j), s - 0.12, txt{s, j}, 'HorizontalAlignment', 'center', 'FontSize', 12, ...
            'FontWeight', 'bold', 'Color', [0.15 0.15 0.15]);
        text(ax, xpos(j), s + 0.22, mk, 'HorizontalAlignment', 'center', 'FontSize', 13, 'Color', tc);
    end
    n = nnz(OK(s, :));
    if n == 4*nC, fc = S.green; else, fc = [0.55 0.55 0.58]; end
    rectangle(ax, 'Position', [xpos(nx) - 0.47, s - 0.45, 0.94, 0.90], 'Curvature', 0.2, ...
        'FaceColor', fc, 'EdgeColor', 'w', 'LineWidth', 2);
    text(ax, xpos(nx), s, sprintf('%d/%d', n, 4*nC), 'HorizontalAlignment', 'center', 'FontSize', 14, ...
        'FontWeight', 'bold', 'Color', 'w');
    text(ax, 0.40, s, strrep(key{s}, '_', '-'), 'HorizontalAlignment', 'right', 'FontSize', 14, ...
        'FontWeight', 'bold', 'Color', S.col(key{s}));
end
for r = 1:4
    x0 = xpos((r - 1)*nC + 1); x1 = xpos(r*nC);
    text(ax, (x0 + x1)/2, -0.25, req{r}, 'HorizontalAlignment', 'center', 'FontSize', 13, ...
        'FontWeight', 'bold', 'Color', S.navy, 'Interpreter', 'tex');
    for c = 1:nC
        text(ax, xpos((r - 1)*nC + c), 0.28, clim_pl{c}, 'HorizontalAlignment', 'center', 'FontSize', 11, ...
            'Color', [0.30 0.30 0.30]);
    end
    plot(ax, [x0 - 0.45, x1 + 0.45], [-0.02 -0.02], '-', 'Color', S.navy, 'LineWidth', 1.5);
end
text(ax, xpos(nx), 0.10, {'spełnione', 'kryteria'}, 'HorizontalAlignment', 'center', 'FontSize', 11, ...
    'Color', [0.30 0.30 0.30]);
thr = {'próg ≥ 80%', 'próg ≥ 10 lat', 'próg < 0,05 p.p.', sprintf('próg < %d°C', P.T_lim)};
for r = 1:4
    x0 = xpos((r - 1)*nC + 1); x1 = xpos(r*nC);
    text(ax, (x0 + x1)/2, nS + 0.68, thr{r}, 'HorizontalAlignment', 'center', 'FontSize', 11, ...
        'Color', [0.35 0.35 0.35]);
end
annotation(fig, 'textbox', [0 0.92 1 0.07], 'String', ...
    'Macierz wymagań: 5 strategii, 3 klimaty, 10 lat eksploatacji', 'EdgeColor', 'none', ...
    'HorizontalAlignment', 'center', 'FontSize', 18, 'FontWeight', 'bold', 'Color', S.navy);
annotation(fig, 'textbox', [0 0.875 1 0.05], 'String', ...
    'Wartości z symulacji E05 (SOH, litowanie, temperatura) i E13 (czas do 80% SOH, horyzont 25 lat). Zielone pole i ✓: kryterium spełnione.', ...
    'EdgeColor', 'none', 'HorizontalAlignment', 'center', 'FontSize', 11.5, 'Color', [0.35 0.35 0.35]);
save_fig(fig, 'macierz_wymagan');
end
