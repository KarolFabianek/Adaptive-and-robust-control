function Z = nasa_soc_validation(P0)
%NASA_SOC_VALIDATION  Estymatory SOC na pomiarach rozładowań ogniwa NASA B0005.
%
%   Z = nasa_soc_validation(P0)
%   Kalibracja: OCV z krzywych ładowania 1,5 A i rozładowania 2 A z jednego
%   cyklu, R0, R1 i tau z dopasowania do tego rozładowania. Pozostałe
%   rozładowania służą do sprawdzenia. SOC odniesienia to całka prądu
%   względem pojemności zmierzonej w danym rozładowaniu. Estymator zna
%   pojemność z poprzedniego rozładowania, startuje z SOC = 80% zamiast 100%.
root = fileparts(fileparts(mfilename('fullpath')));
d = load(fullfile(root, 'data', 'B0005.mat')); c = d.B0005.cycle;
ty = {c.type}; id = find(strcmp(ty, 'discharge')); ic = find(strcmp(ty, 'charge'));
D = cell(numel(id), 1); Q = zeros(numel(id), 1);
for k = 1:numel(id), D{k} = record(c(id(k)).data); Q(k) = D{k}.Q; end

%% Kalibracja na drugim rozładowaniu i poprzedzającym je ładowaniu
k0 = 2; X = D{k0};
Y = record(c(ic(find(ic < id(k0), 1, 'last'))).data);
s = (0.02:0.02:0.98)';
on = X.I < -1.8; vD = interp_mono(X.soc(on), X.V(on), s);
cc = Y.I > 1.45 & Y.V < 4.19; vC = interp_mono(Y.q(cc)/Y.q(end), Y.V(cc), s);
R = (vC - vD)/3.5; last = find(~isnan(R), 1, 'last');
R(last+1:end) = R(last);
ocv = vD + 2.0*R; ocv(end) = min(ocv(end), X.V(1));
P = P0; P.Q_cell_Ah = Q(k0); P.Ea_R = 0; P.kR_soc = 0;
P.ocv_soc = [0; s; 1]'; P.ocv_v = cummax([ocv(1) - (ocv(2) - ocv(1)); ocv; X.V(1)])';
cost = @(p) fit_error(P, X, p);
p = fminsearch(cost, [0.09 0.05 60], optimset('Display', 'off', 'MaxFunEvals', 400));
P.R0_ref = p(1); P.R1_ref = p(2); P.tau1 = p(3);
P.ekf.sigma_V = 0.02; P.ekf.s0_soc = 0.20; P.ekf.s0_b = 0.02; P.ekf.q_b = 1e-6; P.ekf.q_r = 3e-4;

%% Sprawdzenie na pozostałych rozładowaniach
Z.ty = {'CC', 'EKF', 'EKF_AR'}; n = numel(id); E = nan(n, 3); r = nan(n, 1); Z.ex = {};
for k = k0+1:n
    X = D{k}; m = numel(X.t); H = zeros(m, 3); P.Q_cell_Ah = Q(k-1); s0 = X.soc(1) - 0.20;
    e1 = soc_ekf_init(P, s0, 'EKF'); e2 = soc_ekf_init(P, s0, 'EKF_AR'); cc = s0; rk = ones(m, 1);
    for i = 1:m
        dt = X.dt(i);
        H(i, :) = [cc, e1.x(1), e2.x(1)]; rk(i) = e2.x(4);
        e1 = soc_ekf(P, e1, X.I(i), X.V(i), X.T(i), 1, dt); e2 = soc_ekf(P, e2, X.I(i), X.V(i), X.T(i), 1, dt);
        cc = cc + X.I(i)*dt/3600/P.Q_cell_Ah;
    end
    w = X.t > 300 & X.soc > 0.05;
    E(k, :) = 100*sqrt(mean((H(w, :) - X.soc(w)).^2, 1));
    r(k) = mean(rk(X.soc > 0.3 & X.soc < 0.6));
    if k == 10 || k == n - 8, Z.ex{end+1} = struct('n', k, 't', X.t, 'soc', X.soc, 'soc_hat', H); end
end
v = (k0+1:n)'; SOH = Q/Q(k0);
Z.T = table(v, SOH(v), E(v, 1), E(v, 2), E(v, 3), r(v), 'VariableNames', {'cycle', 'SOH', 'rmse_cc_pp', 'rmse_ekf_pp', 'rmse_ekf_ar_pp', 'r_hat'});
b = [ones(numel(v), 1), 1 - SOH(v)]\r(v); Z.fit = [b(1), b(2)/b(1)];
Z.summary = table(Z.ty', mean(E(v, :))', median(E(v, :))', max(E(v, :))', [NaN; NaN; Z.fit(2)], 'VariableNames', ...
    {'estimator', 'rmse_mean_pp', 'rmse_median_pp', 'rmse_worst_pp', 'gamma_R_fit'});
Z.P = P; Z.s = s; Z.vD = vD; Z.vC = vC;
fprintf('   B0005: R0 = %.0f mOhm, R1 = %.0f mOhm, tau = %.0f s, błąd dopasowania %.0f mV\n', 1e3*p(1), 1e3*p(2), p(3), 1e3*cost(p));
end

function X = record(z)
% Pomiar w kolumnach, ładunek i SOC odniesienia, do końca przepływu prądu
X.t = z.Time(:); X.V = z.Voltage_measured(:); X.I = z.Current_measured(:); X.T = z.Temperature_measured(:);
n = find(abs(X.I) > 0.05, 1, 'last');
f = {'t', 'V', 'I', 'T'};
for k = 1:4, X.(f{k}) = X.(f{k})(1:n); end
X.dt = [diff(X.t); 1];
X.q = cumtrapz(X.t, abs(X.I))/3600; X.Q = X.q(end);
X.soc = 1 - X.q/X.Q;
end

function v = interp_mono(x, y, s)
[x, i] = unique(x(:)); y = y(:);
v = interp1(x, y(i), s);
end

function e = fit_error(P, X, p)
if any(p <= 0), e = 1; return, end
v1 = 0; r = zeros(numel(X.t), 1);
for k = 1:numel(X.t)
    r(k) = ocv_nmc(P, X.soc(k)) + v1 + p(1)*X.I(k) - X.V(k);
    a = exp(-X.dt(k)/p(3)); v1 = a*v1 + p(2)*(1 - a)*X.I(k);
end
e = sqrt(mean(r(X.soc > 0.05).^2));
end
