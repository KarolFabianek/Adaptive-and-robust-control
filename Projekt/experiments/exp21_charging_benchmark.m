function out = exp21_charging_benchmark()
%EXP21_CHARGING_BENCHMARK  E21. Szybkie ładowanie modelu na tle samochodów seryjnych.
%
%   Ładowanie od 10 do 80% SOC przy 25°C, pakiet w temperaturze otoczenia,
%   bez dojazdu. Porównanie czasu, średniej i największej mocy ładowania
%   z danymi EV Database dla samochodów z baterią podobnej pojemności.
%   Dane referencyjne to szacunki EV Database dla warunków optymalnych
%   (stan 24.12.2026), a nie pomiary tego projektu.
P = bms_params();
S = plot_style();
fprintf('\n=== E21: szybkie ładowanie na tle samochodów seryjnych ===\n');

ref = { ...
    'MG4 Electric 64 kWh',      61.7, 'NMC', 142, 107, 25
    'CUPRA Born 58 kWh',        58.0, 'NMC', 124,  75, 34
    'Tesla Model 3 RWD (2025)', 60.0, 'LFP', 175, 110, 24};
Tref = cell2table(ref, 'VariableNames', {'vehicle','usable_kWh','cathode','P_max_kW','P_avg_10_80_kW','t_10_80_min'});

o = struct('Ta', 25, 'soc_plug', 0.10, 'soc_target', 0.80, 'drive_s', 0);
st = {'STD_90', 'LIFE'};
R = cell(0, 6); L = cell(1, 2);
for k = 1:2
    [r, L{k}] = simulate_session(P, strategy_config(P, st{k}), o);
    ch = L{k}.t > 0;
    Pw = L{k}.I(ch).*L{k}.V(ch)*P.ns/1000;
    R(end+1, :) = {['model ' S.short(st{k})], P.E_pack_kWh, 'NMC', max(Pw), r.E_in_kWh/(r.t_charge_min/60), r.t_charge_min}; %#ok<AGROW>
    fprintf('   model %-6s 10-80%%: %.1f min, moc średnia %.0f kW, największa %.0f kW, średnio %.2fC\n', ...
        S.short(st{k}), r.t_charge_min, R{end, 5}, R{end, 4}, R{end, 5}/P.E_pack_kWh);
end
T = [cell2table(R, 'VariableNames', Tref.Properties.VariableNames); Tref];
T.C_avg = T.P_avg_10_80_kW./T.usable_kWh;
save_csv(T, 'e21_charging_benchmark');
for k = 1:height(Tref)
    fprintf('   %-25s 10-80%%: %2.0f min, moc średnia %3.0f kW, największa %3.0f kW, średnio %.2fC (%s)\n', ...
        Tref.vehicle{k}, Tref.t_10_80_min(k), Tref.P_avg_10_80_kW(k), Tref.P_max_kW(k), T.C_avg(k + 2), Tref.cathode{k});
end

fig = figure('Position', [80 80 1400 470]);
tiledlayout(1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on
for k = 1:2
    ch = L{k}.t > 0;
    plot(100*L{k}.soc(ch), L{k}.I(ch).*L{k}.V(ch)*P.ns/1000, 'Color', S.col(st{k}), 'DisplayName', ['model ' S.short(st{k})]);
end
cr = {[0.45 0.45 0.45], [0.3 0.3 0.3], [0.1 0.1 0.1]}; ls = {'--', '-.', ':'};
ha = {'center', 'left', 'left'}; va = {'bottom', 'top', 'top'};
for k = 1:height(Tref)
    yline(Tref.P_avg_10_80_kW(k), ls{k}, [Tref.vehicle{k} ', średnio'], 'Color', cr{k}, 'LabelHorizontalAlignment', ha{k}, ...
        'LabelVerticalAlignment', va{k}, 'FontSize', 10, 'LineWidth', 1.3, 'HandleVisibility', 'off');
end
xlabel('SOC [%]'); ylabel('Moc ładowania [kW]'); xlim([10 80]); ylim([0 160]);
legend('Location', 'southwest');
title('Moc ładowania modelu i średnia moc samochodów od 10 do 80%');
nexttile; hold on
v = T.t_10_80_min; n = height(T);
b = barh(1:n, v, 0.6); b.FaceColor = 'flat';
b.CData = [S.col('STD_90'); S.col('LIFE'); repmat(S.grey, n - 2, 1)];
for k = 1:n
    text(v(k) + 0.5, k, sprintf('%s min, %s C', num_pl(v(k), 1), num_pl(T.C_avg(k), 2)), 'FontSize', 10);
end
set(gca, 'YTick', 1:n, 'YTickLabel', T.vehicle, 'YDir', 'reverse');
xlabel('Czas ładowania od 10 do 80% [min]'); xlim([0 45]);
title('Czas ładowania i średni C-rate (EV Database, szacunki)');
save_fig(fig, 'e21_charging_benchmark');
out = T;
end
