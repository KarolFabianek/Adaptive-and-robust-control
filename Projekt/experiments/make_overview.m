function make_overview()
%MAKE_OVERVIEW  Plansza z najważniejszymi wynikami i animacja 10 lat w Dubaju.
S = plot_style();
root = fileparts(fileparts(mfilename('fullpath')));
read_result = @(n) readtable(fullfile(root, 'results', [n '.csv']), 'TextType', 'char');
E5 = read_result('e05_lifetime_summary'); E11 = read_result('e11_parking_protection');
E2 = read_result('e02_fast_charge'); E6 = read_result('e06_monte_carlo_stats_madryt'); E13 = read_result('e13_service_life');
pl = @num_pl;
select_row = @(T, c, s) T(strcmp(T.climate, c) & strcmp(T.strategy, s), :);
key = {'STD_100','STD_90','LIFE','LIFE_ADAPT','LIFE_PRO'};
clim = {'opole','madryt','dubaj'};

fig = figure('Position', [40 40 1500 900]);
tl = tiledlayout(3, 4, 'TileSpacing', 'loose', 'Padding', 'loose');
title(tl, 'Bateria, która po 10 latach zachowuje ponad 80% pojemności', 'FontWeight', 'bold', 'FontSize', 20, 'Color', S.navy);
a = E2(strcmp(E2.strategy, 'STD_90') & E2.Ta_C == 0, :); b = E2(strcmp(E2.strategy, 'LIFE') & E2.Ta_C == 0, :);
p = select_row(E11, 'dubaj', 'LIFE_PRO'); q = select_row(E5, 'dubaj', 'STD_100');
k1 = E6.P_meet_80_pct(strcmp(E6.strategy, 'STD_90')); k2 = E6.P_meet_80_pct(strcmp(E6.strategy, 'LIFE_ADAPT'));
card = {[pl(p.SOH_10y_pct, 1) '%'], 'SOH po 10 latach w Dubaju', ['LIFE-PRO, typowy BMS: ' pl(q.SOH_10y_pct, 1) '%'], S.purple
        [pl(b.t_charge_min, 0) ' min'], 'ładowanie od 20 do 80% przy 0°C', ['LIFE, typowy BMS: ' pl(a.t_charge_min, 0) ' min'], S.blue
        [pl(p.Tc_max_operation_C, 1) '°C'], 'najwyższa temperatura rdzenia, Dubaj', ['LIFE-PRO, typowy BMS: ' pl(q.Tc_max_operation_C, 1) '°C'], S.orange
        [pl(k2, 0) '%'], {'losowych pakietów spełnia', 'wymaganie (Madryt)'}, ['LIFE-ADAPT, typowy BMS: ' pl(k1, 0) '%'], S.green};
for k = 1:4
    ax = nexttile; axis(ax, 'off'); xlim([0 1]); ylim([0 1]);
    text(0.5, 0.72, card{k,1}, 'FontSize', 36, 'FontWeight', 'bold', 'Color', card{k,4}, 'HorizontalAlignment', 'center');
    text(0.5, 0.36, card{k,2}, 'FontSize', 13, 'VerticalAlignment', 'middle', 'Color', S.navy, 'HorizontalAlignment', 'center');
    text(0.5, 0.16, card{k,3}, 'FontSize', 12, 'Color', S.grey, 'HorizontalAlignment', 'center');
end
nexttile([2 2]); hold on
Y = zeros(3, 5); L = Y;
for c = 1:3
    for s = 1:5
        if s < 5, r = select_row(E5, clim{c}, key{s}); else, r = select_row(E11, clim{c}, key{s}); end
        Y(c, s) = 100 - r.SOH_10y_pct; L(c, s) = select_row(E13, clim{c}, key{s}).years_to_80pct;
    end
end
grouped_bars(Y, S, key, 1, inf);
yline(20, '--', 'Color', S.red, 'DisplayName', 'granica', 'Layer', 'bottom');
ylim([0 40]); ylabel('Utrata pojemności [%]'); title('Utrata pojemności po 10 latach (granica 20%)');
legend('Location', 'northwest', 'NumColumns', 3);
nexttile([2 2]); hold on
grouped_bars(L, S, key, 1, 25);
yline(10, '--', 'Color', S.red, 'Layer', 'bottom');
ylim([0 28]); ylabel('Lata'); title('Czas do spadku pojemności do 80% (wymaganie 10 lat)');
save_fig(fig, 'przeglad_wynikow');

%% Animacja
M = cell(1, 3); kk = {'STD_100', 'LIFE_ADAPT', 'LIFE_PRO'};
for k = 1:3, M{k} = read_result(['e05_monthly_dubaj_' kk{k}]); end
fig = figure('Position', [40 40 960 460], 'Color', 'w');
try theme(fig, 'light'); catch, end
tl = tiledlayout(1, 5, 'TileSpacing', 'compact', 'Padding', 'compact');
ax = nexttile(tl, [1 3]); hold(ax, 'on');
yline(ax, 80, '--', '80%', 'Color', S.red);
for k = 3:-1:1, h(k) = plot(ax, 0, 100, 'Color', S.col(kk{k}), 'LineWidth', 2.5); end
xlim(ax, [0 10]); ylim(ax, [66 100]); xlabel(ax, 'Czas eksploatacji [lata]'); ylabel(ax, 'SOH [%]');
title(ax, 'Dubaj, 10 lat codziennej jazdy');
bx = nexttile(tl, [1 2]); hold(bx, 'on'); axis(bx, 'off'); xlim(bx, [0.3 3.7]); ylim(bx, [-0.22 1.25]);
for k = 1:3
    rectangle(bx, 'Position', [k-0.32, 0, 0.64, 1], 'Curvature', 0.12, 'EdgeColor', S.navy, 'LineWidth', 2);
    rectangle(bx, 'Position', [k-0.12, 1.01, 0.24, 0.05], 'FaceColor', S.navy, 'EdgeColor', S.navy);
    rr(k) = rectangle(bx, 'Position', [k-0.27, 0.03, 0.54, 0.94], 'Curvature', 0.1, 'FaceColor', S.col(kk{k}), 'EdgeColor', 'none'); %#ok<AGROW>
    text(bx, k, -0.1, S.short(kk{k}), 'HorizontalAlignment', 'center', 'FontSize', 12, 'Color', S.navy);
    tt(k) = text(bx, k, 1.15, '100%', 'HorizontalAlignment', 'center', 'FontSize', 17, 'FontWeight', 'bold', 'Color', S.navy); %#ok<AGROW>
end
f = fullfile(root, 'figures', 'animacja_10_lat.gif');
fr = [0:2:120, 120*ones(1, 12)];
map = [];
for j = 1:numel(fr)
    m = fr(j);
    for k = 1:3
        y = 100*[1; M{k}.SOH(1:m)];
        set(h(k), 'XData', (0:m)/12, 'YData', y);
        rr(k).Position(4) = 0.94*y(end)/100;
        tt(k).String = [pl(y(end), 1) '%'];
    end
    drawnow;
    I = print(fig, '-RGBImage', '-r96');
    if isempty(map), [X, map] = rgb2ind(I, 64, 'nodither');
        imwrite(X, map, f, 'gif', 'LoopCount', Inf, 'DelayTime', 0.08);
    else
        X = rgb2ind(I, map, 'nodither');
        imwrite(X, map, f, 'gif', 'WriteMode', 'append', 'DelayTime', 0.08);
    end
end
close(fig);
fprintf('   animacja: figures/animacja_10_lat.gif\n');
end

function grouped_bars(Z, S, key, dec, cap)
b = bar(Z, 0.86, 'EdgeColor', 'w');
for s = 1:numel(key)
    b(s).FaceColor = S.col(key{s}); b(s).DisplayName = S.short(key{s});
    tx = strrep(compose(['%.' num2str(dec) 'f'], Z(:, s)), '.', ',');
    if isfinite(cap), tx(Z(:, s) >= cap) = {sprintf('>%d', cap)}; end
    text(b(s).XEndPoints, b(s).YEndPoints, tx, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', 'FontSize', 10.5, ...
        'BackgroundColor', 'w', 'Margin', 0.5);
end
xticks(1:3); xticklabels({'Opole', 'Madryt', 'Dubaj'}); set(gca, 'XGrid', 'off');
end
