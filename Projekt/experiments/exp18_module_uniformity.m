function T = exp18_module_uniformity()
%EXP18_MODULE_UNIFORMITY  E18. Równomierność temperatury w pakiecie z modułów.
%
%   Model skupiony opisuje średnią pakietu. Tutaj pakiet ma 4 moduły chłodzone
%   szeregowo jedną pętlą cieczy (module_offsets). Ciecz nagrzewa się wzdłuż
%   pakietu, więc moduł przy wylocie jest cieplejszy od modułu przy wlocie.
%   Moduły mają rozrzut pojemności 1%, a pojemność pakietu wyznacza
%   najsłabszy moduł. Okresowa zmiana kierunku przepływu (rewersja) zamienia
%   rolami moduły przy wlocie i wylocie.
%   Część 1: szybkie ładowanie przy 35°C, różnica temperatur modułów
%            w funkcji przepływu cieczy i okresu rewersji.
%   Część 2: 10 lat w Madrycie i Dubaju, SOH modułów i pakietu.
P = bms_params();
S = plot_style();
fprintf('\n=== E18: równomierność temperatury w pakiecie z modułów ===\n');

Pm = P;
Pm.n_mod = 4;
rs = RandStream('mt19937ar', 'Seed', 18);
cap = 1 + 0.01*randn(rs, 1, Pm.n_mod);
Pm.mod_cap = cap/min(cap);
w_lpm = 1070*3300/60000;              % [W/K] na 1 l/min glikolu 50%
o = struct('Ta', 35, 'soc_plug', 0.2, 'drive_s', 0);
cfg = strategy_config(P, 'LIFE');

%% Część 1: szybkie ładowanie przy 35°C
flows = [5 10 15 20 30 40];
revs = [0 30 60 120 300 600 1200];
rows = {};
for f = flows
    for r = [0 120]
        [res, lg] = session(Pm, f*w_lpm, r);
        rows(end+1, :) = {f, r, max(lg.Tc_hot - lg.Tc_cold), res.Tc_max_module, res.dQ_ppm}; %#ok<AGROW>
    end
end
for r = revs(~ismember(revs, [0 120]))
    [res, lg] = session(Pm, 20*w_lpm, r);
    rows(end+1, :) = {20, r, max(lg.Tc_hot - lg.Tc_cold), res.Tc_max_module, res.dQ_ppm}; %#ok<AGROW>
end
A = cell2table(rows, 'VariableNames', {'flow_l_min','reversal_period_s','dT_modules_max_K','Tc_hot_module_max_C','dQ_worst_module_ppm'});
A = sortrows(A, {'flow_l_min','reversal_period_s'});
save_csv(A, 'e18_session_uniformity');
[~, L0] = session(Pm, 20*w_lpm, 0);
[~, L1] = session(Pm, 20*w_lpm, 120);
pick = @(f, r) A.dT_modules_max_K(A.flow_l_min == f & A.reversal_period_s == r);
fprintf('   35°C, 20 l/min: różnica temperatur modułów %.2f K, z rewersją co 120 s %.2f K\n', pick(20, 0), pick(20, 120));
fprintf('   10 l/min: %.2f K, 40 l/min: %.2f K\n', pick(10, 0), pick(40, 0));

%% Część 2: 10 lat eksploatacji
climates = {'madryt', 'dubaj'};
strategies = {'STD_90', 'LIFE_ADAPT', 'LIFE_PRO'};
variants = {'model skupiony', '4 moduły', '4 moduły, rewersja 120 s'};
rows = {};
mods = struct();
for c = climates
    for s = strategies
        for v = 1:numel(variants)
            Pv = Pm;
            switch v
                case 1, Pv = P;
                case 3, Pv.flow_rev_s = 120;
            end
            [~, in] = simulate_lifetime(Pv, s{1}, c{1});
            m = in.SOH_modules;
            rows(end+1, :) = {c{1}, s{1}, variants{v}, 100*in.SOH_10y, 100*min(m), 100*max(m), ...
                in.Tc_max_active, in.Tc_max_module}; %#ok<AGROW>
            mods.(c{1}).(s{1}){v} = 100*(1 - m./Pv.mod_cap);
        end
        fprintf('   %-7s %-10s SOH pakietu: skupiony %.1f%%, moduły %.1f%%, z rewersją %.1f%%\n', ...
            c{1}, s{1}, rows{end-2, 4}, rows{end-1, 4}, rows{end, 4});
    end
end
T = cell2table(rows, 'VariableNames', {'climate','strategy','model','SOH_pack_10y_pct', ...
    'SOH_module_min_pct','SOH_module_max_pct','Tc_max_operation_C','Tc_max_hot_module_C'});
save_csv(T, 'e18_lifetime_modules');

%% Wykres
fig = figure('Position', [60 60 1300 800]);
tl = tiledlayout(2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Pakiet z 4 modułów chłodzonych szeregowo', 'FontWeight', 'bold', 'FontSize', 14);

nexttile; hold on
plot(L0.t/60, L0.Tc_hot - L0.Tc_cold, 'Color', S.red, 'DisplayName', 'stały kierunek przepływu');
plot(L1.t/60, L1.Tc_hot - L1.Tc_cold, 'Color', S.green, 'DisplayName', 'rewersja co 120 s');
xlabel('Czas ładowania [min]'); ylabel('T_{c,max} - T_{c,min} modułów [K]');
title('Szybkie ładowanie przy 35°C, 20 l/min'); legend('Location', 'northwest');
ylim([0 1.25*max(L0.Tc_hot - L0.Tc_cold)]);

nexttile; hold on
for r = [0 120]
    k = A.reversal_period_s == r & ismember(A.flow_l_min, flows);
    c = S.red; nm = 'stały kierunek'; if r > 0, c = S.green; nm = 'rewersja co 120 s'; end
    plot(A.flow_l_min(k), A.dT_modules_max_K(k), '-o', 'Color', c, 'MarkerFaceColor', c, 'DisplayName', nm);
end
yline(5, '--', 'kryterium 5 K', 'Color', S.grey, 'LabelHorizontalAlignment', 'right', 'HandleVisibility', 'off');
xlabel('Przepływ cieczy [l/min]'); ylabel('Największa różnica temperatur [K]');
title('Dobór przepływu cieczy'); legend('Location', 'northeast');

nexttile; hold on
k = A.flow_l_min == 20 & A.reversal_period_s > 0;
plot(A.reversal_period_s(k), A.dT_modules_max_K(k), '-o', 'Color', S.blue, 'MarkerFaceColor', S.blue);
yline(pick(20, 0), ':', 'stały kierunek', 'Color', S.red, 'LabelHorizontalAlignment', 'left');
set(gca, 'XScale', 'log'); xticks(revs(revs > 0));
xlabel('Okres rewersji przepływu [s]'); ylabel('Największa różnica temperatur [K]');
title('Rewersja przepływu, 20 l/min');

nexttile; hold on
M = vertcat(mods.dubaj.LIFE_PRO{2:3});
x = 1:Pm.n_mod;
h1 = plot(x - 0.1, M(1, :), 'o', 'Color', S.red, 'MarkerFaceColor', S.red, 'MarkerSize', 10);
h2 = plot(x + 0.1, M(2, :), 's', 'Color', S.green, 'MarkerFaceColor', S.green, 'MarkerSize', 10);
text(x - 0.1, M(1, :) - 0.025, arrayfun(@(v) num_pl(v, 2), M(1, :), 'UniformOutput', false), ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'top', 'FontSize', 9, 'Color', S.red);
text(x + 0.1, M(2, :) + 0.025, arrayfun(@(v) num_pl(v, 2), M(2, :), 'UniformOutput', false), ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 9, 'Color', S.green);
yline(mods.dubaj.LIFE_PRO{1}, ':', 'Color', 'k', 'HandleVisibility', 'off');
text(1.55, mods.dubaj.LIFE_PRO{1} - 0.012, 'model skupiony', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'top', 'FontSize', 9);
xlim([0.5 Pm.n_mod + 0.5]); ylim([min(M(:)) - 0.15, max(M(:)) + 0.3]);
xticks(1:Pm.n_mod); xticklabels(arrayfun(@(k) sprintf('moduł %d', k), 1:Pm.n_mod, 'UniformOutput', false));
ylabel('Utrata pojemności [%] (oś ucięta)'); title('Dubaj, LIFE-PRO: starzenie modułów, wlot 1, wylot 4');
legend([h1 h2], {'stały kierunek', 'rewersja co 120 s'}, 'Location', 'northwest');
save_fig(fig, 'e18_module_uniformity');

    function [res, lg] = session(Pv, G, rev)
        Pv.G_fluid = G;
        Pv.flow_rev_s = rev;
        [res, lg] = simulate_session(Pv, cfg, o);
    end
end
