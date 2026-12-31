function T = exp28_robust_anode_limit(N)
%EXP28_ROBUST_ANODE_LIMIT  E28. Limit prądu odporny i adaptacyjny przy nieznanej rezystancji.
%
%   Limit LIFE korzysta z rezystancji anody R_an z modelu. Zapas phi_margin
%   chroni przed litowaniem, gdy błąd względny R_an nie przekracza
%       delta = phi_margin/(U_an - phi_margin).
%   Przy większym błędzie porównano:
%     LIFE       limit nominalny z zapasem 15 mV
%     LIFE_ROB   limit dla najgorszego przypadku, R_an większa o 43%
%     LIFE_ADR   R_an z estymaty rezystancji (górna granica przedziału
%                ufności filtru soc_ekf) i 10% zapasu na resztę błędu
%     MPC_ADR    sterowanie predykcyjne z limitem anody jak w LIFE_ADR
%     wzorzec    LIFE, która zna prawdziwe parametry pakietu i stan
%   N losowych sesji: wspólna zmiana rezystancji od -20 do +30%, dodatkowa
%   zmiana R_an +-10%, otoczenie od -15 do 15°C, z dojazdem i bez, czujniki
%   z przesunięciem +-2 A, wzmocnieniem +-1% i błędem SOC +-5 p.p.
if nargin < 1, N = 200; end
P = bms_params(); S = plot_style();
fprintf('\n=== E28: odporny i adaptacyjny limit potencjału anody ===\n');

%% 1. Analiza: dopuszczalny błąd R_an
soc = (0.2:0.01:0.9)'; U = arrayfun(@(s) anode_ocp(P, s), soc);
mr = [0.005 0.015 0.030];
tol = 100*mr./max(U - mr, 1e-3);
A = table(soc, 1e3*U, tol(:, 1), tol(:, 2), tol(:, 3), 'VariableNames', {'SOC', 'U_an_mV', 'tol_5mV_pct', 'tol_15mV_pct', 'tol_30mV_pct'});
save_csv(A, 'e28_margin_tolerance');
fprintf('   zapas 15 mV: dopuszczalny błąd R_an od %.0f%% (SOC 20%%) do %.0f%% (SOC 80%%)\n', tol(1, 2), tol(abs(soc - 0.8) < 1e-6, 2));

%% 2. Losowe sesje
rs = RandStream('mt19937ar', 'Seed', 28); q = rand(rs, N, 7);
st = {'STD_90', 'LIFE', 'LIFE_ROB', 'LIFE_ADR', 'MPC_ADR', 'wzorzec'}; nc = numel(st);
R = nan(N, nc, 5); c = 0.8 + 0.5*q(:, 1); a = 0.9 + 0.2*q(:, 2); rh = nan(N, 1);
for i = 1:N
    Pt = P; Pt.R0_ref = c(i)*P.R0_ref; Pt.R1_ref = c(i)*P.R1_ref; Pt.R_an_ref = c(i)*a(i)*P.R_an_ref;
    o = struct('Ta', -15 + 30*q(i, 3), 'soc_plug', 0.2, 'drive_s', 900*(q(i, 4) > 0.5));
    sn = struct('e_soc', 0.1*(q(i, 5) - 0.5), 'off_I', 4*(q(i, 6) - 0.5), 'gain_I', 0.02*(q(i, 7) - 0.5), 'seed', i);
    for j = 1:nc
        oj = o;
        if j < nc
            oj.sensor = sn; [r, L] = simulate_session(Pt, strategy_config(P, st{j}), oj, P);
        else
            r = simulate_session(Pt, strategy_config(P, 'LIFE'), oj, Pt);
        end
        R(i, j, :) = [r.t_charge_min, r.phi_min_mV, r.Q_pl_ppm, r.dQ_ppm, 100*r.soc_end];
        if j == 4, rh(i) = L.r_hat(end); end
    end
end
v = @(k, f) f(R(:, :, k))';
T = table(st', v(1, @median), v(1, @max), v(2, @min), 100*mean(R(:, :, 2) < 0)', v(3, @mean), v(3, @max), v(4, @mean), ...
    'VariableNames', {'limit', 't_median_min', 't_worst_min', 'phi_worst_mV', 'share_below_0V_pct', 'plating_mean_ppm', 'plating_worst_ppm', 'dQ_mean_ppm'});
save_csv(T, 'e28_robust_limit'); disp(T);
save_csv(table((1:N)', c, a, c.*a, rh, 'VariableNames', {'case_nr', 'r_common', 'r_anode', 'r_an_total', 'r_hat'}), 'e28_cases');
fprintf('   estymata rezystancji: błąd RMS %.1f%%, największy %.1f%%\n', 100*rms(rh./c - 1), 100*max(abs(rh./c - 1)));

%% Wykres
nm = {'STD-90', 'LIFE', 'LIFE-ROB', 'LIFE-ADR', 'MPC-ADR', 'wzorzec'}; cl = {S.orange, S.blue, S.navy, S.green, S.purple, S.grey};
fig = figure('Position', [40 40 1480 800]);
tiledlayout(2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on; cm = {S.grey, S.blue, S.navy};
for k = 1:3, plot(100*soc, tol(:, k), 'Color', cm{k}, 'DisplayName', sprintf('zapas %d mV', round(1e3*mr(k)))); end
yline(43, '--', 'najgorszy przypadek +43%', 'Color', S.red, 'HandleVisibility', 'off'); ylim([0 60]); xlim([20 90]);
xlabel('SOC [%]'); ylabel('Dopuszczalny błąd R_{an} [%]'); title('Odporność zapasu potencjału anody'); legend('Location', 'northwest');
nexttile; hold on
for j = [2 3 4], plot(100*(c.*a - 1), R(:, j, 2), '.', 'MarkerSize', 13, 'Color', cl{j}, 'DisplayName', nm{j}); end
yline(0, 'k--', 'litowanie poniżej 0 V', 'HandleVisibility', 'off'); ylim([-60 70]);
xlabel('Błąd modelu R_{an} [%]'); ylabel('Najmniejszy potencjał anody [mV]'); title(sprintf('%d losowych sesji', N)); legend('Location', 'northeast');
nexttile; hold on
plot([0.75 1.35], [0.75 1.35], 'k--'); plot(c, rh, '.', 'MarkerSize', 13, 'Color', S.green);
xlabel('Rzeczywisty mnożnik rezystancji'); ylabel('Estymata z filtru'); title('Estymata rezystancji na końcu sesji'); axis([0.75 1.35 0.75 1.35]);
nexttile; hold on
b = bar(T.share_below_0V_pct, 'FaceColor', 'flat'); b.CData = vertcat(cl{:});
text(1:nc, T.share_below_0V_pct + 1.5, arrayfun(@(x) [num_pl(x, 1) '%'], T.share_below_0V_pct, 'UniformOutput', false), 'HorizontalAlignment', 'center');
set(gca, 'XTick', 1:nc, 'XTickLabel', nm); ylabel('Sesje z litowaniem [%]'); title('Udział sesji z potencjałem poniżej 0 V'); ylim([0 55]);
nexttile; hold on
dt = R(:, :, 1) - R(:, nc, 1);
for j = 2:nc-1
    x = sort(dt(:, j));
    patch(j - 1 + 0.3*[-1 1 1 -1], x(max(1, round(N*[0.05 0.05 0.95 0.95]))), cl{j}, 'FaceAlpha', 0.35, 'EdgeColor', 'none');
    plot(j - 1 + [-0.3 0.3], mean(x)*[1 1], 'Color', cl{j}, 'LineWidth', 3); text(j - 1, x(round(0.95*N)) + 0.25, ['średnia ' strrep(num_pl(mean(x), 1), '-', '−')], 'FontSize', 11, 'HorizontalAlignment', 'center');
end
yline(0, 'k:'); set(gca, 'XTick', 1:nc-2, 'XTickLabel', nm(2:nc-1)); xlim([0.5 nc-1.5]); ylim([-2 6]);
ylabel('Czas względem wzorca [min]'); title('Koszt ochrony: 5-95% sesji');
nexttile; hold on
Pt = P; k = 1.3; Pt.R0_ref = k*P.R0_ref; Pt.R1_ref = k*P.R1_ref; Pt.R_an_ref = k*P.R_an_ref;
for j = 2:4
    [~, L] = simulate_session(Pt, strategy_config(P, st{j}), struct('Ta', -5, 'soc_plug', 0.2, 'drive_s', 0, 'sensor', struct('off_I', 1)), P);
    w = 1:find([L.I(2:end) < 0.6*L.I(1:end-1); true] & L.t > 600, 1);   % do wyłączenia prądu
    plot(L.t(w)/60, 1e3*L.phi(w), 'Color', cl{j}, 'DisplayName', nm{j});
end
yline(0, 'k--', 'HandleVisibility', 'off'); xlabel('Czas [min]'); ylabel('Potencjał anody [mV]'); ylim([-40 100]);
title('−5°C, rezystancja większa o 30%'); legend('Location', 'northeast');
save_fig(fig, 'e28_limit_anody');
end
