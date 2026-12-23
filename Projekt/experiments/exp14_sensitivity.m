function T = exp14_sensitivity()
%EXP14_SENSITIVITY  E14. Wrażliwość SOH po 10 latach na parametry i sposób użytkowania.
%
%   Regulator zna wartości nominalne, zmienia się tylko obiekt albo użytkowanie.
P = bms_params();
S = plot_style();
fprintf('\n=== E14: analiza wrażliwości (Madryt) ===\n');
q = {'starzenie kalendarzowe \pm30%',   @(P, s) scale_param(P, 'k_cal', 1 + 0.3*s)
     'starzenie cykliczne \pm30%',      @(P, s) scale_param(P, 'k_cyc', 1 + 0.3*s)
     'energia aktywacji \pm10%',        @(P, s) scale_param(P, 'Ea_cal', 1 + 0.1*s)
     'wpływ napięcia \pm30%',           @(P, s) scale_param(P, 'kV_cal', 1 + 0.3*s)
     'temperatura klimatu \pm4 K',      @(P, s) P
     'przebieg dzienny \pm50%',         @(P, s) scale_param(P, 'km_per_day', 1 + 0.5*s)
     'szybkie ładowania 0 albo 8/mies.', @(P, s) setfield(P, 'dc_per_month', 4 + 4*s)
     'litowanie \times0,5 albo \times2', @(P, s) scale_param(P, 'k_pl', 2^s)};
strategies = {'STD_90', 'LIFE_ADAPT'};
n = size(q, 1); H = zeros(n, 2, 2); H0 = zeros(1, 2);
for j = 1:2
    [~, i] = simulate_lifetime(P, strategies{j}, 'madryt'); H0(j) = 100*i.SOH_10y;
    for k = 1:n
        for s = [-1 1]
            o = struct('dT_amb', 4*s*(k == 5));
            [~, i] = simulate_lifetime(q{k, 2}(P, s), strategies{j}, 'madryt', o, P);
            H(k, j, (s + 3)/2) = 100*i.SOH_10y;
        end
    end
    fprintf('   %s gotowe\n', strategies{j});
end
span = abs(H(:,:,2) - H(:,:,1));
nm = regexprep(q(:, 1), {'\\pm', '\\times'}, {'+/-', 'x'});
T = table(nm, H(:,1,1), H(:,1,2), span(:,1), H(:,2,1), H(:,2,2), span(:,2), 'VariableNames', ...
    {'parameter','STD90_low','STD90_high','STD90_span_pp','ADAPT_low','ADAPT_high','ADAPT_span_pp'});
save_csv(T, 'e14_sensitivity');
disp(T); fprintf('   nominalnie: STD-90 %.1f%%, LIFE-ADAPT %.1f%%\n', H0);

[~, o] = sort(span(:, 1));
fig = figure('Position', [60 60 1300 520]);
tl = tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Wrażliwość SOH po 10 latach, klimat Madryt', 'FontWeight', 'bold', 'FontSize', 14);
for j = 1:2
    nexttile; hold on
    for k = 1:n
        for s = 1:2
            v = H(o(k), j, s); c = S.blue; if s == 2, c = S.orange; end
            rectangle('Position', [min(v, H0(j)), k-0.3, max(abs(v - H0(j)), 0.02), 0.6], 'FaceColor', c, 'EdgeColor', 'none');
        end
    end
    xline(H0(j), 'Color', S.navy, 'LineWidth', 1.5);
    xline(80, '--', '80%', 'Color', S.red, 'LabelVerticalAlignment', 'bottom');
    yticks(1:n); ylim([0.4 n + 0.6]); xlim([74 90]);
    if j == 1, yticklabels(q(o, 1)); else, yticklabels([]); end
    xlabel('SOH po 10 latach [%]');
    title(sprintf('%s: %s%%', S.short(strategies{j}), num_pl(H0(j), 1)));
end
h = [patch(nan, nan, S.blue, 'EdgeColor', 'none'), patch(nan, nan, S.orange, 'EdgeColor', 'none')];
legend(h, {'mniejsza wartość', 'większa wartość'}, 'Location', 'southeast');
save_fig(fig, 'e14_sensitivity');
end

function P = scale_param(P, n, k)
P.(n) = P.(n)*k;
end
