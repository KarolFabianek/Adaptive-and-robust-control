function T = exp27_mpc_charging()
%EXP27_MPC_CHARGING  E27. Sterowanie predykcyjne szybkim ładowaniem na tle reguł LIFE.
%
%   Pytanie: ile traci strategia LIFE, oparta na prostych limitach, względem
%   regulatora, który optymalizuje prąd i temperaturę w ruchomym horyzoncie.
%   Auto podłączone zimne, bez podgrzewania w drodze, SOC od 20 do 80%.
%   1. Porównanie w 6 temperaturach dla stacji 300 A i 500 A.
%   2. Waga energii: czas ładowania i energia układu termicznego.
%   3. Długość horyzontu.
P = bms_params(); S = plot_style();
fprintf('\n=== E27: sterowanie predykcyjne szybkim ładowaniem ===\n');
o = struct('soc_plug', 0.20, 'drive_s', 0);
st = {'STD_90', 'LIFE', 'MPC'}; Tas = [-20 -10 0 10 25 35];

%% 1. Porównanie
rows = {}; X = cell(2, 3);
for Icap = [300 500]
    Pk = P; Pk.I_dc_max = Icap;
    for Ta = Tas
        o.Ta = Ta;
        for j = 1:3
            [r, L] = simulate_session(Pk, strategy_config(Pk, st{j}), o);
            m = L.mpc; if isempty(m), m = struct('n_qp', 0, 'kkt', NaN); end
            rows(end+1, :) = {Icap, Ta, st{j}, r.t_charge_min, r.E_TM_kWh, r.dQ_ppm, r.Q_pl_ppm, r.Tc_max, r.phi_min_mV, r.done, m.n_qp, m.kkt}; %#ok<AGROW>
            if Ta == -10 && Icap == 300, X{1, j} = L; elseif Ta == 10 && Icap == 300, X{2, j} = L; end
        end
    end
end
T = cell2table(rows, 'VariableNames', {'I_station_A', 'Ta_C', 'strategy', 't_charge_min', 'E_thermal_kWh', 'dQ_ppm', ...
    'plating_ppm', 'Tc_max_C', 'phi_min_mV', 'finished', 'qp_solved', 'kkt_max'});
save_csv(T, 'e27_mpc_sessions'); disp(T);

%% 2. Waga energii
wE = [0 0.1 0.3 0.6 1 1.5 2 3]; rows = {}; Tw = [-10 0 10];
for Ta = Tw
    o.Ta = Ta;
    for w = wE
        Pk = P; Pk.mpc.w_E = w; r = simulate_session(Pk, strategy_config(Pk, 'MPC'), o);
        rows(end+1, :) = {Ta, w, r.t_charge_min, r.E_TM_kWh, r.dQ_ppm}; %#ok<AGROW>
    end
end
W = cell2table(rows, 'VariableNames', {'Ta_C', 'w_E_min_per_kWh', 't_charge_min', 'E_thermal_kWh', 'dQ_ppm'});
save_csv(W, 'e27_mpc_weights');

%% 3. Horyzont
Nh = [2 5 10 20 30 45 60]; rows = {};
for Ta = [-20 -10]
    o.Ta = Ta;
    for n = Nh
        Pk = P; Pk.mpc.N = n; [r, L] = simulate_session(Pk, strategy_config(Pk, 'MPC'), o);
        rows(end+1, :) = {Ta, n*P.mpc.Ts/60, r.t_charge_min, r.E_TM_kWh, r.dQ_ppm, L.mpc.kkt}; %#ok<AGROW>
    end
end
H = cell2table(rows, 'VariableNames', {'Ta_C', 'horizon_min', 't_charge_min', 'E_thermal_kWh', 'dQ_ppm', 'kkt_max'});
save_csv(H, 'e27_mpc_horizon'); disp(H);

%% Wykres
g = @(I, s) T(T.I_station_A == I & strcmp(T.strategy, s), :);
fig = figure('Position', [40 40 1480 800]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
yl = {'Prąd pakietu [A]', 'T_c [°C]', 'Sterowanie termiczne u'}; f = {'I', 'Tc', 'u'};
for k = 1:3
    nexttile; hold on
    for j = [2 3], plot(X{1, j}.t/60, X{1, j}.(f{k}), 'Color', S.col(st{j}), 'DisplayName', S.short(st{j})); end
    xlabel('Czas [min]'); ylabel(yl{k}); xlim([0 33]);
    if k == 1, title('Otoczenie −10°C, stacja 300 A'); legend('Location', 'southeast'); ylim([0 330]);
    elseif k == 2, title('Temperatura rdzenia');
    else, yline(0, 'k:'); ylim([-1.1 1.1]); title('Grzanie u < 0, chłodzenie u > 0');
    end
end
nexttile; hold on
b = bar(categorical(string(Tas), string(Tas)), [g(300, 'LIFE').t_charge_min, g(300, 'MPC').t_charge_min, g(500, 'LIFE').t_charge_min, g(500, 'MPC').t_charge_min]);
cb = {S.blue, S.red, S.blue, S.red}; nb = {'LIFE, 300 A', 'MPC, 300 A', 'LIFE, 500 A', 'MPC, 500 A'};
for k = 1:4, b(k).FaceColor = cb{k}; b(k).FaceAlpha = 1 - 0.55*(k > 2); b(k).DisplayName = nb{k}; end
xlabel('Temperatura otoczenia [°C]'); ylabel('Czas 20-80% [min]'); title('Czas ładowania'); legend('Location', 'northeast');
nexttile; hold on; cw = {S.navy, S.blue, S.orange};
for k = 1:3
    w = W(W.Ta_C == Tw(k), :); l = g(300, 'LIFE'); l = l(l.Ta_C == Tw(k), :);
    plot(w.t_charge_min, w.E_thermal_kWh, '-o', 'Color', cw{k}, 'MarkerFaceColor', cw{k}, 'MarkerSize', 5, 'DisplayName', sprintf('MPC, %d°C', Tw(k)));
    plot(l.t_charge_min, l.E_thermal_kWh, 'p', 'MarkerSize', 15, 'MarkerFaceColor', cw{k}, 'MarkerEdgeColor', 'k', 'DisplayName', sprintf('LIFE, %d°C', Tw(k)));
end
xlabel('Czas 20-80% [min]'); ylabel('Energia układu termicznego [kWh]'); title('Waga energii od 0 do 3 min/kWh'); legend('Location', 'northeast'); xlim([20 46]);
nexttile; hold on; cw = {S.purple, S.navy}; Th = [-20 -10];
for k = 1:2
    h = H(H.Ta_C == Th(k), :); l = g(300, 'LIFE'); l = l(l.Ta_C == Th(k), :);
    plot(h.horizon_min, h.t_charge_min, '-o', 'Color', cw{k}, 'MarkerFaceColor', cw{k}, 'DisplayName', sprintf('MPC, %d°C', Th(k)));
    yline(l.t_charge_min, '--', 'Color', cw{k}, 'DisplayName', sprintf('LIFE, %d°C', Th(k)));
end
xlabel('Horyzont predykcji [min]'); ylabel('Czas 20-80% [min]'); title('Za krótki horyzont nie grzeje baterii'); legend('Location', 'northeast');
save_fig(fig, 'e27_mpc');
end
