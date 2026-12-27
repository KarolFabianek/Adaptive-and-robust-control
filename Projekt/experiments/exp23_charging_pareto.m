function out = exp23_charging_pareto()
%EXP23_CHARGING_PARETO  E23. Front Pareto parametrów szybkiego ładowania.
%
%   Sesja jak w E02: 15 min jazdy autostradą, ładowanie od 20 do 80% SOC.
%   Siatka czterech parametrów sterowania ładowaniem strategii LIFE:
%     prąd ładowarki I_cap          200, 250, 300 A
%     zapas potencjału anody        0, 15, 30, 50 mV
%     temperatura zadana ładowania  25, 30, 35°C
%     podgrzewanie przed ładowaniem bez, do 15, 22, 28°C
%   Dla każdej kombinacji: czas ładowania i utrata pojemności w sesji.
%   Punkt dopuszczalny spełnia wymaganie 4: Tc < 40°C i brak litowania.
%   Front Pareto to punkty dopuszczalne, których nie da się poprawić
%   w jednym kryterium bez pogorszenia drugiego.
%
%   Nastawy z frontu (Tref 25°C, podgrzewanie do 15°C) sprawdza na koniec
%   symulacja 10 lat strategii LIFE-PRO w trzech klimatach.
P0 = bms_params();
S = plot_style();
fprintf('\n=== E23: front Pareto parametrów szybkiego ładowania ===\n');
Tas = [0 25 35];
Icap = [200 250 300];
marg = [0 15 30 50]/1000;
Tref = [25 30 35];
Tpre = [NaN 15 22 28];                       % NaN: bez podgrzewania
[g1, g2, g3, g4] = ndgrid(Icap, marg, Tref, Tpre);
G = [g1(:) g2(:) g3(:) g4(:)];
n = size(G, 1);
rows = cell(0, 13);
t0 = tic;
for a = 1:numel(Tas)
    o = struct('Ta', Tas(a), 'soc_plug', 0.20, 'drive_s', 900);
    for i = 1:n
        P = P0; cfg = strategy_config(P0, 'LIFE');
        cfg.I_cap = G(i, 1); P.phi_margin = G(i, 2); P.Tref_charge = G(i, 3);
        if isnan(G(i, 4)), cfg.precond = 0; else, P.T_precond = G(i, 4); end
        r = simulate_session(P, cfg, o);
        ok = r.done && r.Tc_max < P.T_lim && r.Q_pl_ppm < 0.05;
        rows(end+1, :) = {Tas(a), 'siatka', G(i, 1), 1000*G(i, 2), G(i, 3), G(i, 4), r.t_charge_min, r.dQ_ppm, ...
            r.Q_pl_ppm, r.Tc_max, r.phi_min_mV, r.E_TM_kWh, ok}; %#ok<AGROW>
    end
    for s = {'STD_90', 'LIFE'}
        r = simulate_session(P0, strategy_config(P0, s{1}), o);
        ok = r.done && r.Tc_max < P0.T_lim && r.Q_pl_ppm < 0.05;
        rows(end+1, :) = {Tas(a), s{1}, NaN, NaN, NaN, NaN, r.t_charge_min, r.dQ_ppm, r.Q_pl_ppm, r.Tc_max, ...
            r.phi_min_mV, r.E_TM_kWh, ok}; %#ok<AGROW>
    end
    fprintf('   %3d°C: %d sesji, %.0f s\n', Tas(a), n + 2, toc(t0));
end
T = cell2table(rows, 'VariableNames', {'Ta_C','point','I_cap_A','phi_margin_mV','Tref_charge_C','T_precond_C', ...
    't_charge_min','dQ_session_ppm','Q_plating_ppm','Tc_max_C','phi_min_mV','E_TM_kWh','feasible'});
T.pareto = false(height(T), 1);

sumr = cell(0, 12);
for a = 1:numel(Tas)
    k = find(T.Ta_C == Tas(a) & strcmp(T.point, 'siatka') & T.feasible);
    nd = pareto_front(T.t_charge_min(k), T.dQ_session_ppm(k));
    T.pareto(k(nd)) = true;
    L = T(T.Ta_C == Tas(a) & strcmp(T.point, 'LIFE'), :);
    D = T(T.Ta_C == Tas(a) & strcmp(T.point, 'STD_90'), :);
    f = k(nd);
    dq_front = min(T.dQ_session_ppm(f(T.t_charge_min(f) <= L.t_charge_min + 1e-9)));
    if isempty(dq_front), dq_front = NaN; end
    [~, j] = min(T.t_charge_min(f)); fast = T(f(j), :);
    nfeas = numel(k);
    sumr(end+1, :) = {Tas(a), nfeas, n, L.t_charge_min, L.dQ_session_ppm, dq_front, L.dQ_session_ppm - dq_front, ...
        D.t_charge_min, D.dQ_session_ppm, D.Q_plating_ppm, fast.t_charge_min, fast.dQ_session_ppm}; %#ok<AGROW>
    fprintf(['   %3d°C: dopuszczalne %d z %d. LIFE %.1f min i %.0f ppm, front przy tym czasie %.0f ppm. ' ...
        'STD-90 %.1f min, %.0f ppm, litowanie %.0f ppm. Najszybszy dopuszczalny %.1f min\n'], sumr{end, [1:6 8:11]});
end
Ssum = cell2table(sumr, 'VariableNames', {'Ta_C','n_feasible','n_grid','LIFE_t_min','LIFE_dQ_ppm','front_dQ_at_LIFE_t_ppm', ...
    'LIFE_gap_ppm','STD90_t_min','STD90_dQ_ppm','STD90_plating_ppm','fastest_feasible_t_min','fastest_feasible_dQ_ppm'});
save_csv(T, 'e23_pareto_points');
save_csv(Ssum, 'e23_pareto_summary');

%% Nastawy z frontu w 10 latach eksploatacji (LIFE-PRO)
Pt = P0; Pt.Tref_charge = 25; Pt.T_precond = 15;
clim = {'opole', 'madryt', 'dubaj'};
rows = cell(0, 9);
for c = 1:numel(clim)
    [~, ia] = simulate_lifetime(P0, 'LIFE_PRO', clim{c});
    [~, ib] = simulate_lifetime(Pt, 'LIFE_PRO', clim{c});
    rows(end+1, :) = {clim{c}, 100*ia.SOH_10y, 100*ib.SOH_10y, 100*(ib.SOH_10y - ia.SOH_10y), ...
        ia.E_TM_kWh_year, ib.E_TM_kWh_year, ia.t_dc_mean_min, ib.t_dc_mean_min, ib.Tc_max_active}; %#ok<AGROW>
    fprintf('   LIFE-PRO, %-6s SOH po 10 latach %.2f%%, z nastawami z frontu %.2f%% (%+.2f p.p.), energia %.0f i %.0f kWh/rok\n', ...
        clim{c}, rows{end, 2:6});
end
Life = cell2table(rows, 'VariableNames', {'climate','SOH_10y_LIFE_PRO_pct','SOH_10y_tuned_pct','diff_pp', ...
    'E_thermal_LIFE_PRO_kWh_per_year','E_thermal_tuned_kWh_per_year','t_dc_mean_LIFE_PRO_min','t_dc_mean_tuned_min', ...
    'Tc_max_active_tuned_C'});
save_csv(Life, 'e23_tuned_lifetime');
plot_pareto(S, T, Tas, Life);
out = struct('points', T, 'summary', Ssum, 'lifetime', Life);
end

function plot_pareto(S, T, Tas, Life)
fig = figure('Position', [40 40 1600 950]);
tl = tiledlayout(2, 6, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'E23. Parametry szybkiego ładowania: front Pareto czasu i utraty pojemności (dojazd 15 min, od 20 do 80% SOC)', ...
    'FontWeight', 'bold', 'FontSize', 14);
cp = {S.grey, S.green, S.blue, S.purple};
np = {'bez podgrzewania', 'podgrzewanie do 15°C', 'podgrzewanie do 22°C', 'podgrzewanie do 28°C'};
pre = [NaN 15 22 28];
for a = 1:numel(Tas)
    nexttile([1 2]); hold on
    g = T(T.Ta_C == Tas(a) & strcmp(T.point, 'siatka'), :);
    bad = ~g.feasible;
    plot(g.t_charge_min(bad), g.dQ_session_ppm(bad), 'x', 'Color', [0.72 0.72 0.72], 'MarkerSize', 7, 'LineWidth', 1.2);
    for c = 1:4
        if isnan(pre(c)), m = isnan(g.T_precond_C); else, m = g.T_precond_C == pre(c); end
        m = m & g.feasible;
        plot(g.t_charge_min(m), g.dQ_session_ppm(m), 'o', 'MarkerSize', 6, 'MarkerEdgeColor', 'w', ...
            'MarkerFaceColor', cp{c}, 'LineWidth', 0.5);
    end
    f = sortrows(g(g.pareto, :), 't_charge_min');
    stairs(f.t_charge_min, f.dQ_session_ppm, '-', 'Color', S.navy, 'LineWidth', 2.2);
    L = T(T.Ta_C == Tas(a) & strcmp(T.point, 'LIFE'), :);
    D = T(T.Ta_C == Tas(a) & strcmp(T.point, 'STD_90'), :);
    plot(L.t_charge_min, L.dQ_session_ppm, 'p', 'MarkerSize', 20, 'MarkerFaceColor', S.blue, 'MarkerEdgeColor', 'k');
    plot(D.t_charge_min, D.dQ_session_ppm, 'd', 'MarkerSize', 12, 'MarkerFaceColor', S.orange, 'MarkerEdgeColor', 'k');
    if D.Q_plating_ppm > 0.05
        text(D.t_charge_min, 1.12*D.dQ_session_ppm, {'STD-90:', sprintf('litowanie %s ppm', num_pl(D.Q_plating_ppm, 0))}, ...
            'Color', S.orange, 'FontSize', 10.5, 'VerticalAlignment', 'bottom', 'HorizontalAlignment', 'center');
    end
    xlabel('Czas ładowania od 20 do 80% [min]'); ylabel('Utrata pojemności w sesji [ppm]');
    title(sprintf('Otoczenie %d°C', Tas(a)));
    xl = xlim; yl = ylim;
    ylim([0 yl(2)]); xlim([max(15, xl(1)) xl(2)]);
end
% Wspólna legenda z obiektów pomocniczych
ax = nexttile(1);
h = gobjects(8, 1);
h(1) = plot(ax, nan, nan, '-', 'Color', S.navy, 'LineWidth', 2.2);
h(2) = plot(ax, nan, nan, 'p', 'MarkerSize', 14, 'MarkerFaceColor', S.blue, 'MarkerEdgeColor', 'k');
h(3) = plot(ax, nan, nan, 'd', 'MarkerSize', 10, 'MarkerFaceColor', S.orange, 'MarkerEdgeColor', 'k');
for c = 1:4
    h(3 + c) = plot(ax, nan, nan, 'o', 'MarkerSize', 7, 'MarkerEdgeColor', 'w', 'MarkerFaceColor', cp{c});
end
h(8) = plot(ax, nan, nan, 'x', 'Color', [0.72 0.72 0.72], 'MarkerSize', 8, 'LineWidth', 1.2);
legend(ax, h, [{'front Pareto', 'LIFE (nastawy projektu)', 'STD-90 (typowy BMS)'}, np, {'litowanie albo T_c ≥ 40°C'}], ...
    'Location', 'northeast', 'FontSize', 9.5);
% Utrata w sesji: STD-90, LIFE i nastawy z frontu przy czasie LIFE
nexttile([1 3]); hold on
Y = zeros(numel(Tas), 3); tt = Y;
for a = 1:numel(Tas)
    g = T(T.Ta_C == Tas(a), :);
    L = g(strcmp(g.point, 'LIFE'), :); D = g(strcmp(g.point, 'STD_90'), :);
    k = strcmp(g.point, 'siatka') & g.I_cap_A == 300 & g.phi_margin_mV == 15 & g.Tref_charge_C == 25 & g.T_precond_C == 15;
    Y(a, :) = [D.dQ_session_ppm, L.dQ_session_ppm, g.dQ_session_ppm(k)];
    tt(a, :) = [D.t_charge_min, L.t_charge_min, g.t_charge_min(k)];
end
b = bar(Y, 'grouped', 'EdgeColor', 'none');
b(1).FaceColor = S.orange; b(2).FaceColor = S.blue; b(3).FaceColor = S.navy;
for j = 1:3
    xt = b(j).XEndPoints;
    for a = 1:numel(Tas)
        text(xt(a), Y(a, j) + 4, sprintf('%s min', num_pl(tt(a, j), 1)), 'HorizontalAlignment', 'center', ...
            'FontSize', 9.5, 'Color', [0.25 0.25 0.25]);
    end
end
set(gca, 'XTick', 1:numel(Tas), 'XTickLabel', arrayfun(@(t) sprintf('%d°C', t), Tas, 'UniformOutput', false));
ylabel('Utrata pojemności w sesji [ppm]'); ylim([0 1.18*max(Y(:))]);
legend({'STD-90', 'LIFE', 'nastawy z frontu: Tref 25°C, podgrzewanie do 15°C'}, 'Location', 'northwest');
title('Jedna sesja: utrata pojemności, nad słupkami czas ładowania');
% 10 lat LIFE-PRO
nexttile([1 3]); hold on
Z = [Life.SOH_10y_LIFE_PRO_pct, Life.SOH_10y_tuned_pct];
b = bar(Z, 'grouped', 'EdgeColor', 'none');
b(1).FaceColor = S.purple; b(2).FaceColor = S.navy;
for j = 1:2
    xt = b(j).XEndPoints;
    e = [Life.E_thermal_LIFE_PRO_kWh_per_year, Life.E_thermal_tuned_kWh_per_year];
    for c = 1:height(Life)
        text(xt(c), Z(c, j) + 0.3, [num_pl(Z(c, j), 1) '%'], 'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'bottom', 'FontSize', 10.5, 'FontWeight', 'bold');
        text(xt(c), 75.6, {num_pl(e(c, j), 0), 'kWh/rok'}, 'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'bottom', 'FontSize', 9.5, 'Color', 'w');
    end
end
yline(80, '--', 'Color', S.red, 'LineWidth', 1.5);
set(gca, 'XTick', 1:height(Life), 'XTickLabel', {'Opole', 'Madryt', 'Dubaj'});
ylim([75 96]); ylabel('SOH po 10 latach [%]');
legend({'LIFE-PRO', 'LIFE-PRO z nastawami z frontu', 'wymaganie: SOH ≥ 80%'}, 'Location', 'northeast');
title('10 lat: SOH (nad słupkiem) i energia układu termicznego (w słupku)');
save_fig(fig, 'e23_charging_pareto');
end
