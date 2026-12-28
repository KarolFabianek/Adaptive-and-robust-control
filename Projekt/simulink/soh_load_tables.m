function L = soh_load_tables(strategy, climate)
%SOH_LOAD_TABLES  Miesięczne obciążenie baterii w funkcji miesiąca, lambda i SOH.
%
%   L = soh_load_tables(strategy, climate)
%   Tablice L.S (stres starzenia: dni zastępcze, cykle zastępcze, litowanie),
%   L.E (energia układu termicznego [kWh]) i L.T (najwyższa Tc w pracy [°C])
%   mają wymiary: miesiąc x lambda x SOH. Punkty siatki liczy simulate_day,
%   tak samo jak simulate_lifetime: dzień roboczy i dzień w trasie z wagami.
%   Wynik jest zapisany w data/soh_tables.mat i liczony ponownie tylko po
%   zmianie parametrów P.
P = bms_params();
f = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'data', 'soh_tables.mat');
key = [strategy '_' climate];
if isfile(f)
    W = load(f);
    if isequaln(W.P, P) && isfield(W.tab, key), L = W.tab.(key); return, end
    if isequaln(W.P, P), tab = W.tab; else, tab = struct(); end
else
    tab = struct();
end
fprintf('   tablice obciążenia %s, %s: obliczenia kilka sekund\n', strategy, climate);
L = compute_tables(P, strategy, climate);
tab.(key) = L;
save(f, 'P', 'tab');
end

function L = compute_tables(P, strategy, climate)
C = climate_profile(climate); cfg0 = strategy_config(P, strategy);
L.lam = [0 0.3 0.5 0.75 1]; L.soh = [0.8 0.9 1];
if ~cfg0.adaptive
    L.lam = [0 1]; L.soh = [0.65 0.8:0.02:1];   % gęsto, bo litowanie zimą zależy progowo od SOH
end
days_m = 365/12; w = [days_m - P.dc_per_month, P.dc_per_month];
sz = [12, numel(L.lam), numel(L.soh)];
L.S = zeros([sz 3]); L.E = zeros(sz); L.T = zeros(sz);
for j = 1:sz(2)
    cfg = cfg0;
    if cfg.adaptive, cfg = apply_lambda(P, cfg, L.lam(j)); end
    if ~cfg.adaptive && j > 1
        L.S(:, j, :, :) = L.S(:, 1, :, :); L.E(:, j, :) = L.E(:, 1, :); L.T(:, j, :) = L.T(:, 1, :);
        continue
    end
    for s = 1:sz(3)
        for m = 1:12
            doy = (m - 0.5)*days_m;
            st = init_state(ambient_temp(C, doy, 0, 0), cfg.soc_ac, L.soh(s));
            st = simulate_day(P, P, cfg, st, C, doy, false);       % doba rozbiegowa
            [~, D1] = simulate_day(P, P, cfg, st, C, doy, false);
            [~, D2] = simulate_day(P, P, cfg, st, C, doy, true);
            L.S(m, j, s, :) = w(1)*D1.S + w(2)*D2.S;
            L.E(m, j, s) = w(1)*D1.E_TM_kWh + w(2)*D2.E_TM_kWh;
            L.T(m, j, s) = max(D1.Tc_max_active, D2.Tc_max_active);
        end
    end
end
end
