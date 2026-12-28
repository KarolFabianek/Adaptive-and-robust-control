function T = exp24_regulator_methods(N)
%EXP24_REGULATOR_METHODS  E24. Metody sterowania optymalnego, odpornego i adaptacyjnego.
%
%   Siedem regulatorów chłodzenia w tej samej próbie stanowiskowej:
%     PI, GS   regulatory z wykładu, GS_FF regulator projektu ze sprzężeniem w przód
%     LQI      dyskretny LQR z całkowaniem
%     HINF     sprzężenie od stanu H-nieskończoność
%     SMC      regulator ślizgowy
%     MRAC     LQI z adaptacją według modelu odniesienia
%   1. Synteza i zapasy stabilności pętli z obserwatorem.
%   2. Próba stanowiskowa: skoki strat, zmiana wartości zadanej, awaria 40%
%      chłodzenia, dla pakietu nominalnego i N losowych pakietów.
%   3. Skala awarii od 0 do 80% utraty sprawności chłodzenia.
%   4. Te same regulatory w sesji szybkiego ładowania przy 25 i 35°C.
if nargin < 1, N = 200; end
P = bms_params(); S = plot_style(); D = design_regulators(P);
fprintf('\n=== E24: metody sterowania chłodzeniem ===\n');
ct = S.reg.keys; nm = S.reg.short; cl = S.reg.col; nc = numel(ct);
dx = [1.3 1.3 1.3 0.75 1.3 1.3 1.3]; dy = [0 0 0 0 0.07 -0.04 0]; ha = {'left','left','left','right','left','left','left'};
fprintf('   LQI: %d iteracji Riccatiego, H∞: gamma_min = %.3f, przyjęta %.2f\n', D.lqi.n_iter, D.hinf.gamma_min, D.hinf.gamma);

%% 1. Synteza i zapasy
G = table({'LQI'; 'HINF'}, [D.lqi.K(1); D.hinf.K(1)], [D.lqi.K(2); D.hinf.K(2)], [D.lqi.K(3); D.hinf.K(3)], ...
    [D.lqi.n_iter; NaN], [D.lqi.rho_min; NaN], [NaN; D.hinf.gamma_min], [NaN; D.hinf.gamma], 'VariableNames', ...
    {'controller','K_Tc','K_Ts','K_z','riccati_iterations','min_distance_to_minus1','gamma_min','gamma'});
save_csv(G, 'e24_design');
w = logspace(-5, 1, 600); rr = 4:0.5:13.5; lin = [1 2 4 5];
rs = RandStream('mt19937ar', 'Seed', 10);
dv = [zeros(1, 4); (2*rand(rs, 100, 4) - 1).*[0.2 0.2 0.1 0.5]];
dly = zeros(numel(rr), 4); rows = cell(4, 7);
for c = 1:4
    ms = zeros(numel(rr), size(dv, 1)); dl = ms; po = ms;
    for i = 1:numel(rr)
        for j = 1:size(dv, 1)
            R = regulator_loop(P, D, ct{lin(c)}, rr(i), w, dv(j, :));
            ms(i, j) = R.Ms; dl(i, j) = R.delay; po(i, j) = R.pole;
        end
    end
    dly(:, c) = min(dl, [], 2);
    R = regulator_loop(P, D, ct{lin(c)}, 9, w);
    rows(c, :) = {ct{lin(c)}, 1e3*R.wc, R.Ms, R.delay, max(ms(:)), min(dl(:)), max(po(:)) < 0};
end
Mg = cell2table(rows, 'VariableNames', {'controller','wc_mrad_s','Ms','delay_margin_s','Ms_worst','delay_margin_worst_s','stable_all'});
save_csv(Mg, 'e24_margins'); disp(Mg);

%% 2. Próba stanowiskowa
sc = bench_scenario(); m = sc.t/60; tau = 15; sig = 0.05;
rs = RandStream('mt19937ar', 'Seed', 24); q = 2*rand(rs, N, 6) - 1;
U = [1 + q(:, 1:5).*[0.2 0.2 0.1 0.5 0.15], 15 + 15*q(:, 6), sig*ones(N, 1)];
Lg = cell(1, nc); mc = zeros(N, nc); rows = cell(nc, 10);
for c = 1:nc
    Lg{c} = simulate_bench(P, D, ct{c}, sc, [1 1 1 1 1 tau sig]);
    a = bench_metrics(Lg{c}, sc);
    b = bench_metrics(simulate_bench(P, D, ct{c}, sc, U), sc);
    mc(:, c) = b.peak_load';
    rows(c, :) = {ct{c}, a.rms_load, a.peak_load, a.peak_fault, a.t_settle, a.activity, ...
        mean(b.rms_load), max(b.peak_load), max(b.peak_fault), 100*mean(b.peak_load > 1)};
end
T = cell2table(rows, 'VariableNames', {'controller','rms_load_K','peak_load_K','peak_fault_K','settling_Tref_min', ...
    'activity_per_h','mc_rms_mean_K','mc_peak_load_worst_K','mc_peak_fault_worst_K','mc_share_above_1K_pct'});
save_csv(T, 'e24_bench'); disp(T);

%% 3. Skala awarii: po awarii straty rosną z 0,5 do 1,4 kW
th = [1 0.8 0.6 0.5 0.4 0.3 0.2]; pk = zeros(numel(th), nc);
s2 = sc; s2.t = (1:2*3600)'; m2 = s2.t/60; s2.Tref = 30 + 0*m2; s2.Q = 500 + 900*(m2 > 60);
for i = 1:numel(th)
    s2.theta = 1 - (1 - th(i))*(m2 > 20);
    for c = 1:nc
        L = simulate_bench(P, D, ct{c}, s2, [1 1 1 1 1 tau sig]);
        pk(i, c) = max(abs(L.Tc(m2 > 60) - 30));
    end
end
F = array2table([th', pk], 'VariableNames', [{'theta'}, strcat(ct, '_peak_K')]);
save_csv(F, 'e24_fault_severity'); disp(F);

%% 4. Sesja szybkiego ładowania: ten sam prąd, różne regulatory chłodzenia
rows = {};
for Ta = [25 35]
    [~, lg] = simulate_session(P, strategy_config(P, 'LIFE'), struct('Ta', Ta, 'soc_plug', 0.2, 'drive_s', 0));
    n = numel(lg.t) - 1;
    s3 = struct('dt', 1, 'Ta', Ta, 'T0', Ta, 't', (1:n)', 'Q', lg.Qgen(1:n), 'Tref', P.Tref_charge*ones(n, 1), 'theta', ones(n, 1));
    for c = 1:nc
        L = simulate_bench(P, D, ct{c}, s3, [1 1 1 1 1 tau sig]);
        rows(end+1, :) = {Ta, ct{c}, max(L.Tc), L.Tc(end), 100*mean(L.u > 0.99)}; %#ok<AGROW>
    end
end
Ss = cell2table(rows, 'VariableNames', {'Ta_C','controller','Tc_max_C','Tc_end_C','saturated_pct'});
save_csv(Ss, 'e24_sessions'); disp(Ss);

%% Wykres 1: porównanie
fig = figure('Position', [40 40 1480 820]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile([1 2]); hold on
stairs(m, sc.Tref, 'k--', 'LineWidth', 1.2, 'DisplayName', 'T_{ref}');
for c = 1:nc, plot(m, Lg{c}.Tc, 'Color', cl{c}, 'LineWidth', 1.8, 'DisplayName', nm{c}); end
ev = {20, 'straty 1 → 3 kW'; 60, '3 → 1,5 kW'; 90, 'T_{ref} 30 → 27°C'; 120, 'chłodzenie −40%'; 150, '1,5 → 1 kW'};
for k = 1:5
    xline(ev{k, 1}, ':', 'Color', S.grey, 'HandleVisibility', 'off');
    text(ev{k, 1} + 1, 34.35, ev{k, 2}, 'FontSize', 10.5, 'Color', [0.25 0.25 0.25]);
end
xlim([0 180]); ylim([26 34.8]); xlabel('Czas [min]'); ylabel('T_c [°C]'); title('Próba stanowiskowa, pakiet nominalny');
legend('Location', 'eastoutside');
nexttile; hold on
for c = 1:nc
    plot(T.activity_per_h(c), T.mc_rms_mean_K(c), 'o', 'MarkerSize', 11, 'MarkerFaceColor', cl{c}, 'MarkerEdgeColor', 'w');
    text(dx(c)*T.activity_per_h(c), T.mc_rms_mean_K(c) + dy(c), nm{c}, 'FontSize', 11.5, 'FontWeight', 'bold', 'HorizontalAlignment', ha{c});
end
set(gca, 'XScale', 'log'); xlim([0.2 1000]); ylim([0 2.7]);
xlabel('Zmienność sterowania \Sigma|\Deltau| na godzinę'); ylabel('RMS uchybu T_c [K]');
title(sprintf('Dokładność i jej cena, %d pakietów', N));
nexttile; hold on
for c = 1:nc, plot(m, Lg{c}.Tc - sc.Tref, 'Color', cl{c}, 'LineWidth', 1.8); end
yline(0, 'k:'); xlim([118 150]); ylim([-0.15 1.45]); xlabel('Czas [min]'); ylabel('T_c - T_{ref} [K]');
title('Awaria 40% chłodzenia w 120. minucie');
nexttile; hold on
for c = 1:nc
    x = sort(mc(:, c));
    patch(c + 0.32*[-1 1 1 -1], x(max(1, round(N*[0.05 0.05 0.95 0.95]))), cl{c}, 'FaceAlpha', 0.35, 'EdgeColor', 'none');
    plot(c + [-0.32 0.32], median(x)*[1 1], 'Color', cl{c}, 'LineWidth', 3);
    plot(c, x(end), 'v', 'MarkerFaceColor', cl{c}, 'MarkerEdgeColor', cl{c}, 'MarkerSize', 6);
end
set(gca, 'XTick', 1:nc, 'XTickLabel', nm); xlim([0.4 nc + 0.6]); ylim([0 6]);
ylabel('Największy uchyb po skoku strat [K]'); title('Losowe pakiety: mediana, 5-95%, najgorszy');
nexttile; hold on
for c = 1:nc, plot(100*(1 - th), pk(:, c), '-o', 'Color', cl{c}, 'MarkerFaceColor', cl{c}, 'MarkerSize', 5); end
xlabel('Utrata sprawności chłodzenia [%]'); ylabel('Największy uchyb [K]'); xlim([0 82]); ylim([0 5.5]);
title('Skok strat 0,5 → 1,4 kW po awarii');
save_fig(fig, 'e24_regulatory');

%% Wykres 2: synteza
fig = figure('Position', [40 40 1480 780]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; semilogy(D.lqi.dX, 'Color', S.blue); grid on
xlabel('Iteracja'); ylabel('||X_{n+1} - X_n|| / ||X_{n+1}||'); title('LQI: iteracja równania Riccatiego');
nexttile; hold on
hu = [1 1.25 1.5 1.75 2 2.5 3 4]; gm = zeros(size(hu));
for k = 1:numel(hu), gm(k) = design_regulators(P, struct('h_u', hu(k))).hinf.gamma_min; end
plot(hu, gm, '-o', 'Color', S.orange, 'MarkerFaceColor', S.orange);
yline(1, '--', 'odporność gwarantowana poniżej 1', 'Color', S.red, 'LabelHorizontalAlignment', 'right');
plot(D.W.h_u, D.hinf.gamma_min, 'kp', 'MarkerSize', 14, 'MarkerFaceColor', 'y');
text(D.W.h_u + 0.1, D.hinf.gamma_min + 0.02, 'przyjęta waga', 'FontSize', 11);
xlabel('Dopuszczalne sterowanie h_u'); ylabel('\gamma_{min}'); title('H∞: granica równania Riccatiego');
nexttile; hold on
for c = 1:4, plot(rr, dly(:, c), 'Color', cl{lin(c)}, 'DisplayName', nm{lin(c)}); end
set(gca, 'YScale', 'log'); xlim([4 13.5]); xlabel('\rho = T_s - T_{chill} [K]'); ylabel('Zapas opóźnienia [s]');
title('Najgorszy zapas opóźnienia, 100 pakietów'); legend('Location', 'best');
nexttile; hold on
for c = 1:4
    R = regulator_loop(P, D, ct{lin(c)}, 9, w);
    plot(w, 1000*R.Tq, 'Color', cl{lin(c)}, 'DisplayName', nm{lin(c)});
end
set(gca, 'XScale', 'log', 'YScale', 'log'); ylim([1e-3 10]); xlim([1e-5 1]); xlabel('\omega [rad/s]'); ylabel('|T_c / Q_{gen}| [K/kW]');
title('Tłumienie strat cieplnych, \rho = 9 K'); legend('Location', 'south');
nexttile; hold on
c = 7; e0 = Lg{4}.Tc; em = Lg{c}.Tc_m;
plot(m, em, 'k--', 'LineWidth', 1.4, 'DisplayName', 'model odniesienia');
plot(m, e0, 'Color', S.blue, 'DisplayName', 'LQI'); plot(m, Lg{c}.Tc, 'Color', S.red, 'DisplayName', 'MRAC');
xlim([118 140]); ylim([26.88 27.3]); xlabel('Czas [min]'); ylabel('T_c [°C]'); title('Awaria 40%: MRAC wraca do modelu szybciej'); legend('Location', 'northeast');
nexttile; hold on
Df = design_regulators(P, struct('gam', 12*D.W.gam));
Lf = simulate_bench(P, Df, 'MRAC', sc, [1 1 1 1 1 tau sig]);
plot(m, 100*Lf.eta, 'Color', [S.orange 0.55], 'LineWidth', 1, 'DisplayName', 'adaptacja 12 razy szybsza');
plot(m, 100*Lg{c}.eta, 'Color', S.red, 'DisplayName', 'przyjęta szybkość');
stairs(m, 100*sc.theta, 'k--', 'LineWidth', 1.4, 'DisplayName', 'wartość rzeczywista');
xlim([0 180]); ylim([40 220]); xlabel('Czas [min]'); ylabel('Estymata sprawności chłodzenia [%]');
title('MRAC: za szybka adaptacja drga'); legend('Location', 'northeast');
save_fig(fig, 'e24_synteza');
end
