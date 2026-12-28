function [T, info] = simulate_lifetime(P, strategy, climate, opts, Pc)
%SIMULATE_LIFETIME  Symulacja 10 lat eksploatacji ze starzeniem i sterowaniem.
%
%   [T, info] = simulate_lifetime(P, strategy, climate)
%   [T, info] = simulate_lifetime(P, strategy, climate, opts, Pc)
%     strategy     'STD_100', 'STD_90', 'LIFE', 'LIFE_ADAPT' albo 'LIFE_PRO'
%     climate      'opole', 'madryt', 'dubaj' albo struktura z climate_profile
%     opts.seed    ziarno szumu pomiaru SOH (domyślnie 1)
%     opts.dT_amb  przesunięcie temperatury klimatu [K] (domyślnie 0)
%     opts.years   horyzont [lata] (domyślnie P.years)
%     opts.sensor  czujniki pomiaru pojemności, [] to pomiar idealny (capacity_estimator)
%     opts.gain_bias względny błąd czujnika prądu przy pomiarze idealnym (domyślnie 0)
%     opts.mod     funkcja cfg = mod(cfg) zmieniająca strategię (E12)
%     opts.daily   true: symulacja każdego dnia roku zamiast dni reprezentatywnych (E19)
%     Pc           parametry modelu znane regulatorom (domyślnie P)
%
%   Metoda wieloskalowa: w każdym miesiącu symulowany jest jeden dzień
%   roboczy i jeden dzień w trasie z szybkim ładowaniem. Stres starzenia
%   z doby mnożony jest przez liczbę dni w miesiącu. Raz w miesiącu
%   aktualizowany jest stan zdrowia, który zmienia pojemność i rezystancję
%   w kolejnym miesiącu.
%
%   Dla P.n_mod > 1 starzenie liczone jest osobno dla każdego modułu.
%   SOH pakietu to pojemność najsłabszego modułu, bo moduły są połączone
%   szeregowo (E18).
%
%   T zawiera wyniki miesięczne, info podsumowanie (między innymi SOH_10y).

if nargin < 4 || isempty(opts), opts = struct(); end
if nargin < 5, Pc = P; end
if ~isfield(opts, 'seed'), opts.seed = 1; end
if ~isfield(opts, 'dT_amb'), opts.dT_amb = 0; end
if ~isfield(opts, 'years'), opts.years = P.years; end
if ~isfield(opts, 'sensor'), opts.sensor = []; end
if ~isfield(opts, 'gain_bias'), opts.gain_bias = 0; end
if ~isfield(opts, 'daily'), opts.daily = false; end

if isstruct(climate), C = climate; else, C = climate_profile(climate); end
if ~isfield(opts, 'mod'), opts.mod = @(c) c; end
cfg = opts.mod(strategy_config(Pc, strategy));
rs = RandStream('mt19937ar', 'Seed', opts.seed);

A = repmat(aging_init(), P.n_mod, 1);
cap = P.mod_cap(:)'.*ones(1, P.n_mod);
sup = [];
n_m = round(12*opts.years);
days_m = 365/12;
day_count = [31 28 31 30 31 30 31 31 30 31 30 31];
n_dc = P.dc_per_month;

% Stan początkowy: 1 stycznia, pakiet w temperaturze otoczenia, SOC równy celowi ładowania AC
st = init_state(ambient_temp(C, 1, 0, opts.dT_amb), cfg.soc_ac, 1);

cols = {'t_years','SOH','SOH_hat','Q_cal','Q_cyc','Q_pl','lambda','soc_ac','I_cap', ...
        'T_park_max','E_TM_kWh','Tc_mean','Tc_max','Tc_max_active','soc_mean','t_dc_min','Ta_mean','Tc_max_module'};
M = nan(n_m, numel(cols));

for m = 1:n_m
    mo = mod(m - 1, 12) + 1;
    doy = (mo - 0.5)*days_m;
    if opts.daily
        % Każdy dzień miesiąca, szybkie ładowania rozłożone równomiernie
        nd = day_count(mo);
        trips = round((1:n_dc)*nd/(n_dc + 1));
        days = cell(1, nd);
        for dd = 1:nd
            [st, days{dd}] = simulate_day(P, Pc, cfg, st, C, sum(day_count(1:mo-1)) + dd - 0.5, ...
                ismember(dd, trips), opts.dT_amb);
        end
        G = month_summary(days, ones(1, nd));
    else
        % Dzień roboczy i dzień w trasie, oba od stanu z początku miesiąca
        st_start = st;
        [st, Dn] = simulate_day(P, Pc, cfg, st_start, C, doy, false, opts.dT_amb);
        days = {Dn}; w = days_m - n_dc;
        if n_dc > 0
            [~, days{2}] = simulate_day(P, Pc, cfg, st_start, C, doy, true, opts.dT_amb);
            w(2) = n_dc;
        end
        G = month_summary(days, w);
    end
    S_m = G.S;
    for k = 1:P.n_mod
        A(k) = aging_update(P, A(k), S_m(k, :));
    end
    [SOH, kw] = min(cap.*[A.SOH]);

    % Pomiar pojemności przez BMS i nadrzędna pętla SOH
    t_y = m/12;
    SOH_meas = capacity_estimator(P, SOH*(1 + opts.gain_bias), rs, opts.sensor);
    [sup, lam] = soh_supervisor(Pc, sup, SOH_meas, t_y);
    if cfg.adaptive
        cfg = opts.mod(apply_lambda(Pc, cfg, lam));
    end
    st.SOH = SOH;
    st.SOH_hat = sup.soh_hat;

    M(m,:) = [t_y, SOH, sup.soh_hat, A(kw).Q_cal, A(kw).Q_cyc, A(kw).Q_pl, cfg.lambda, cfg.soc_ac, cfg.I_cap, ...
              cfg.T_park_max, G.E_TM_kWh, G.Tc_mean, G.Tc_max, G.Tc_max_active, G.soc_mean, G.t_dc_min, ...
              climate_mean(C, doy) + opts.dT_amb, G.Tc_max_module];
end

T = array2table(M, 'VariableNames', cols);
info.strategy = strategy;
info.climate = C.name;
info.SOH_10y = SOH;
info.SOH_modules = cap.*[A.SOH];
info.Q_cal = A(kw).Q_cal; info.Q_cyc = A(kw).Q_cyc; info.Q_pl = A(kw).Q_pl;
info.E_TM_kWh_year = sum(T.E_TM_kWh)/opts.years;
info.t_dc_mean_min = mean(T.t_dc_min, 'omitnan');
info.t_dc_max_min = max(T.t_dc_min);
info.Tc_max = max(T.Tc_max);
info.Tc_max_active = max(T.Tc_max_active);
info.soc_mean = mean(T.soc_mean);
info.lambda_mean = mean(T.lambda);
info.soc_ac_mean = mean(T.soc_ac);
info.Tc_max_module = max(T.Tc_max_module);
info.meets_80 = SOH >= P.SOH_EOL;
end

function G = month_summary(days, w)
%MONTH_SUMMARY  Podsumowanie miesiąca z dób o wagach w (liczba dni danego typu).
G.S = 0; G.E_TM_kWh = 0; G.Tc_mean = 0; G.soc_mean = 0;
G.Tc_max = -Inf; G.Tc_max_active = -Inf; G.Tc_max_module = -Inf;
t_dc = [];
for i = 1:numel(days)
    D = days{i};
    G.S = G.S + w(i)*D.S;
    G.E_TM_kWh = G.E_TM_kWh + w(i)*D.E_TM_kWh;
    G.Tc_mean = G.Tc_mean + w(i)*D.Tc_mean/sum(w);
    G.soc_mean = G.soc_mean + w(i)*D.soc_mean/sum(w);
    G.Tc_max = max(G.Tc_max, D.Tc_max);
    G.Tc_max_active = max(G.Tc_max_active, D.Tc_max_active);
    G.Tc_max_module = max(G.Tc_max_module, D.Tc_max_module);
    if D.t_dc_min > 0
        t_dc(end+1) = D.t_dc_min; %#ok<AGROW>
    end
end
G.t_dc_min = mean([t_dc NaN], 'omitnan');
end
