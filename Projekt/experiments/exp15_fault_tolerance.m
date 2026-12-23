function T = exp15_fault_tolerance(N)
%EXP15_FAULT_TOLERANCE  E15. Awaria chłodzenia podczas szybkiego ładowania.
%   Cztery układy: GS bez nadzoru, GS-SAFE (nadzór temperatury), regulator
%   ślizgowy SMC (odporny) i ADAPT (estymacja sprawności chłodzenia metodą RLS).
if nargin < 1, N = 200; end
P = bms_params();
S = plot_style();
fprintf('\n=== E15: awaria układu chłodzenia ===\n');
ct = {'GS', 'GS_SAFE', 'SMC', 'ADAPT'};
nm = {'GS bez nadzoru', 'GS-SAFE', 'SMC (odporny)', 'ADAPT (adaptacyjny)'};
cl = {S.red, S.orange, S.blue, S.green};

%% Skala awarii
th = [1 0.8 0.6 0.5 0.4 0.3 0.2 0.1 0.05];
rows = {}; Tc = zeros(numel(th), 4); tm = Tc;
for k = 1:numel(th)
    for c = 1:4
        r = simulate_fault(P, P, ct{c}, struct('theta', th(k)));
        Tc(k, c) = r.Tc_max; tm(k, c) = r.t_min;
        rows(end+1, :) = {ct{c}, th(k), r.Tc_max, r.t_min, r.min_above_365, r.min_above_40, r.theta_hat, r.t_detect_s}; %#ok<AGROW>
    end
end
T = cell2table(rows, 'VariableNames', {'controller','theta','Tc_max_C','t_charge_min','min_above_36_5C','min_above_40C','theta_hat','t_detect_s'});
save_csv(T, 'e15_fault_severity');

%% Losowe awarie i losowe pakiety
rs = RandStream('mt19937ar', 'Seed', 15);
M = zeros(N, 4, 3); det = nan(N, 1); err = nan(N, 1); fa = false(N, 2); thv = zeros(N, 1);
for i = 1:N
    q = 2*rand(rs, 1, 4) - 1;
    Pi = P;
    Pi.R0_ref = P.R0_ref*(1 + 0.15*q(1)); Pi.R1_ref = P.R1_ref*(1 + 0.15*q(1));
    Pi.Gcs = P.Gcs*(1 + 0.2*q(2)); Pi.Gcool = P.Gcool*(1 + 0.2*q(3));
    Pi = bms_derive(Pi);
    Ta = 27.5 + 12.5*q(4);
    thv(i) = 0.05 + 0.6*rand(rs);
    o = struct('Ta', Ta, 'T0', min(Ta, 32), 'theta', thv(i), 't_fault', 120 + 600*rand(rs), 'seed', i);
    for c = 1:4
        r = simulate_fault(Pi, P, ct{c}, o);
        M(i, c, :) = [r.Tc_max, r.t_min, r.min_above_365];
    end
    if ~r.false_alarm, det(i) = r.t_detect_s; end
    fa(i, 1) = r.false_alarm;
    err(i) = r.theta_hat - thv(i)*Pi.Gcool/P.Gcool;
    o.theta = 1;
    r = simulate_fault(Pi, P, 'ADAPT', o);
    fa(i, 2) = ~isnan(r.t_detect_s);
end
rows = cell(4, 7);
for c = 1:4
    x = M(:, c, 1);
    rows(c, :) = {ct{c}, mean(x), max(x), 100*mean(x > 36.5), 100*mean(x > P.T_lim), median(M(:, c, 2)), max(M(:, c, 2))};
end
R = cell2table(rows, 'VariableNames', {'controller','Tc_max_mean_C','Tc_max_worst_C','share_above_36_5C_pct','share_above_40C_pct','t_charge_median_min','t_charge_worst_min'});
save_csv(R, 'e15_random_faults');
D = table(N, 100*mean(~isnan(det)), median(det, 'omitnan'), percentile(det(~isnan(det)), 0.95), 100*mean(fa(:, 2)), mean(abs(err)), ...
    'VariableNames', {'N','detected_pct','t_detect_median_s','t_detect_p95_s','false_alarm_healthy_pct','theta_abs_error_mean'});
save_csv(D, 'e15_diagnosis');
disp(R); disp(D);

%% Wykresy
fig = figure('Position', [40 40 1400 800]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
L = cell(1, 4);
for c = 1:4, [~, L{c}] = simulate_fault(P, P, ct{c}, struct('theta', 0.2)); L{c} = L{c}(1:end-1, :); end
nexttile; hold on
for c = 1:4, plot(L{c}(:, 1)/60, L{c}(:, 4), 'Color', cl{c}, 'DisplayName', nm{c}); end
xline(5, ':', 'awaria', 'Color', S.grey, 'LabelVerticalAlignment', 'bottom', 'LabelOrientation', 'horizontal', 'HandleVisibility', 'off');
yline(P.T_lim, '--', '40°C', 'Color', S.red, 'HandleVisibility', 'off');
ylim([28 48]); xlabel('Czas [min]'); ylabel('T_c [°C]'); title('Temperatura rdzenia, chłodzenie spada do 20%');
legend('Location', 'northwest');
nexttile; hold on
for c = 1:4, plot(L{c}(:, 1)/60, L{c}(:, 2), 'Color', cl{c}); end
xline(5, ':', 'Color', S.grey);
ylim([0 320]); xlabel('Czas [min]'); ylabel('Prąd pakietu [A]'); title('Prąd ładowania');
nexttile; hold on
stairs(L{4}(:, 1)/60, 100*L{4}(:, 6), '--', 'Color', S.grey, 'DisplayName', 'wartość rzeczywista');
plot(L{4}(:, 1)/60, 100*L{4}(:, 7), 'Color', S.green, 'DisplayName', 'estymata RLS');
ka = find(L{4}(:, 8) > 0, 1);
plot(L{4}(ka, 1)/60, 100*L{4}(ka, 7), 'o', 'Color', S.red, 'MarkerFaceColor', S.red, ...
    'DisplayName', sprintf('alarm po %d s', round(L{4}(ka, 1) - 300)));
ylim([0 140]); xlabel('Czas [min]'); ylabel('Sprawność chłodzenia [%]'); title('Wykrycie awarii'); legend('Location', 'northeast');
nexttile; hold on
for c = 1:4, plot(100*(1 - th), Tc(:, c), '-o', 'Color', cl{c}, 'MarkerFaceColor', cl{c}, 'MarkerSize', 5); end
yline(P.T_lim, '--', '40°C', 'Color', S.red);
xlabel('Utrata sprawności chłodzenia [%]'); ylabel('T_{c,max} [°C]'); title('Skala awarii a temperatura');
nexttile; hold on
for c = 1:4, plot(100*(1 - th), tm(:, c), '-o', 'Color', cl{c}, 'MarkerFaceColor', cl{c}, 'MarkerSize', 5); end
xlabel('Utrata sprawności chłodzenia [%]'); ylabel('Czas ładowania [min]'); title('Skala awarii a czas ładowania');
nexttile; hold on
for c = 1:4
    plot(sort(M(:, c, 1)), 100*(1:N)'/N, 'Color', cl{c});
end
xline(P.T_lim, '--', '40°C', 'Color', S.red, 'LabelVerticalAlignment', 'bottom');
xlabel('T_{c,max} [°C]'); ylabel('Odsetek przypadków [%]'); title(sprintf('Dystrybuanta, %d losowych awarii', N));
save_fig(fig, 'e15_fault_tolerance');
end

function v = percentile(x, p)
x = sort(x);
v = x(max(1, ceil(p*numel(x))));
end
