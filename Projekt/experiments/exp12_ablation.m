function T = exp12_ablation()
%EXP12_ABLATION  E12. Wkład kolejnych mechanizmów ochrony w SOH po 10 latach.
P = bms_params();
S = plot_style();
fprintf('\n=== E12: wkład mechanizmów ===\n');
climates = {'opole', 'madryt', 'dubaj'};
lab = {'STD-100', 'niższy docelowy SOC', 'ładowanie przed wyjazdem', 'limit anody i podgrzewanie', ...
       'chłodzenie GS w jeździe', 'chłodzenie przy ładowarce', 'pętla SOH', 'chłodzenie postojowe'};
L = strategy_config(P, 'LIFE');
m = {@(c) c
     @(c) set_fields(c, 'soc_ac', L.soc_ac)
     @(c) set_fields(c, 'soc_ac', L.soc_ac, 'jit', 1)
     @(c) set_fields(c, 'soc_ac', L.soc_ac, 'jit', 1, 'plating', 1, 'precond', 1, 'std_table', 0, 'taper', 0)
     @(c) set_fields(c, 'soc_ac', L.soc_ac, 'jit', 1, 'plating', 1, 'precond', 1, 'std_table', 0, 'taper', 0, ...
               'cool_mode', 3, 'ff', 1, 'Tref_drive', L.Tref_drive)};
H = zeros(8, 3); Qc = H; E = H;
for c = 1:3
    for k = 1:8
        if k <= 5
            [~, i] = simulate_lifetime(P, 'STD_100', climates{c}, struct('mod', m{k}));
        else
            n = {'LIFE', 'LIFE_ADAPT', 'LIFE_PRO'};
            [~, i] = simulate_lifetime(P, n{k-5}, climates{c});
        end
        H(k, c) = 100*i.SOH_10y; Qc(k, c) = 100*i.Q_pl; E(k, c) = i.E_TM_kWh_year;
    end
    fprintf('   %s gotowe\n', climates{c});
end
T = table(lab', H(:,1), H(:,2), H(:,3), [0 0 0; diff(H)], E, 'VariableNames', ...
    {'mechanism','opole_SOH_pct','madryt_SOH_pct','dubaj_SOH_pct','gain_pp','E_thermal_kWh_per_year'});
save_csv(splitvars(T), 'e12_ablation');
disp(T);

fig = figure('Position', [60 60 1400 520]);
tl = tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, 'Skąd bierze się trwałość: wkład kolejnych mechanizmów', 'FontWeight', 'bold', 'FontSize', 14);
nm = {'Opole', 'Madryt', 'Dubaj'};
x_lo = 5*floor((min(H(:)) - 1)/5);
for c = 1:3
    nexttile; hold on
    y = flipud(H(:, c)); v = [y(1:end-1) - y(2:end); 0];
    for k = 1:8
        if k == 8
            plot(y(k), k, 'o', 'MarkerSize', 9, 'MarkerFaceColor', S.grey, 'MarkerEdgeColor', 'none');
            tx = sprintf('%.1f%%', y(k)); xt = y(k) + 0.3;
        else
            col = S.green; if v(k) < 0, col = S.red; end
            a = min(y(k), y(k+1)); b = max(y(k), y(k+1));
            rectangle('Position', [a, k-0.3, max(b-a, 0.05), 0.6], 'FaceColor', col, 'EdgeColor', 'none');
            tx = sprintf('%+.1f', v(k)); xt = b;
        end
        text(xt + 0.3, k, strrep(strrep(tx, '.', ','), '-', char(8722)), 'FontSize', 11);
    end
    xline(80, '--', 'Color', S.red);
    yticks(1:8); ylim([0.4 8.6]); xlim([x_lo 94]);
    if c == 1, yticklabels(flip(lab)); else, yticklabels([]); end
    xlabel('SOH po 10 latach [%]');
    title(sprintf('%s: %s%%', nm{c}, num_pl(H(end, c), 1)));
end
save_fig(fig, 'e12_ablation');
end

function c = set_fields(c, varargin)
for k = 1:2:numel(varargin), c.(varargin{k}) = varargin{k+1}; end
end
