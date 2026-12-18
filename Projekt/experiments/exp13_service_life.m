function T = exp13_service_life()
%EXP13_SERVICE_LIFE  E13. Czas do osiągnięcia 80% SOH i koszt baterii na 100 km.
P = bms_params();
S = plot_style();
fprintf('\n=== E13: trwałość do 80%% SOH ===\n');
years = 25;
price_pack = 600*P.E_pack_kWh;   % [Z] 600 zł za kWh pojemności
price_E = 1.0;                   % [Z] 1 zł/kWh
km_year = P.km_per_day*(365 - 12*P.dc_per_month) + 12*P.dc_per_month*2*P.trip_km;
strategies = {'STD_100', 'STD_90', 'LIFE', 'LIFE_ADAPT', 'LIFE_PRO'};
climates = {'opole', 'madryt', 'dubaj'};
rows = {}; Y = zeros(3, 5); K = Y; H = cell(3, 5);
for c = 1:3
    for s = 1:5
        [Tm, i] = simulate_lifetime(P, strategies{s}, climates{c}, struct('years', years));
        h = [1; Tm.SOH]; t = [0; Tm.t_years]; H{c, s} = h;
        k = find(h < P.SOH_EOL, 1);
        if isempty(k)
            life = years; cens = true;
        else
            life = interp1(h(k-1:k), t(k-1:k), P.SOH_EOL); cens = false;
        end
        cost = (price_pack/life + price_E*i.E_TM_kWh_year)/km_year*100;
        Y(c, s) = life; K(c, s) = cost;
        rows(end+1, :) = {climates{c}, strategies{s}, life, double(cens), life*km_year/1000, i.E_TM_kWh_year, cost}; %#ok<AGROW>
    end
    fprintf('   %s gotowe\n', climates{c});
end
T = cell2table(rows, 'VariableNames', {'climate','strategy','years_to_80pct','beyond_horizon', ...
    'distance_thousand_km','E_thermal_kWh_per_year','battery_cost_PLN_per_100km'});
save_csv(T, 'e13_service_life');
disp(T);

fig = figure('Position', [60 60 1300 480]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
for q = 1:2
    nexttile; hold on
    Z = Y; if q == 2, Z = K; end
    b = bar(Z, 0.85, 'EdgeColor', 'w');
    for s = 1:5
        b(s).FaceColor = S.col(strategies{s}); b(s).DisplayName = S.short(strategies{s});
        tx = strrep(compose('%.1f', Z(:, s)), '.', ',');
        if q == 1
            for c = 1:3, if Z(c, s) >= years, tx{c} = sprintf('>%d', years); end, end
        end
        text(b(s).XEndPoints, b(s).YEndPoints, tx, 'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'bottom', 'FontSize', 10);
    end
    xticks(1:3); xticklabels({'Opole', 'Madryt', 'Dubaj'}); set(gca, 'XGrid', 'off');
    if q == 1
        yline(10, '--', 'Color', S.red, 'HandleVisibility', 'off');
        ylabel('Czas do 80% SOH [lata]'); ylim([0 28]); title('Trwałość baterii (wymaganie 10 lat)');
    else
        ylabel('Koszt baterii i chłodzenia [zł/100 km]'); ylim([0 1.15*max(K(:))]);
        title('Koszt zużycia baterii'); legend('Location', 'northwest', 'NumColumns', 2);
    end
end
save_fig(fig, 'e13_service_life');
end
