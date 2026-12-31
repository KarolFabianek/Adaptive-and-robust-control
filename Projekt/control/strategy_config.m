function cfg = strategy_config(P, name, lambda)
%STRATEGY_CONFIG  Konfiguracja strategii ładowania i zarządzania temperaturą.
%
%   cfg = strategy_config(P, name)           poziom ochrony lambda = P.lambda0
%   cfg = strategy_config(P, name, lambda)
%
%   Strategie z wykładu (porównanie regulatorów chłodzenia):
%     CC          stałe chłodzenie u = 0,2 i profil prądu bez nadzoru
%     PI          regulator PI o stałych nastawach
%     GS          regulator PI z harmonogramem nastaw według rho = Ts - Tchill
%     GS_SAFE     GS z kompensacją strat cieplnych i nadzorem prądu
%   Strategie dla 10 lat eksploatacji:
%     STD_100     typowy BMS: tablica prądu, ładowanie AC do 100% od razu
%     STD_90      jak STD_100, ładowanie do 90%
%     LIFE        GS z kompensacją, limit prądu z potencjału anody,
%                 podgrzewanie przed szybkim ładowaniem, ładowanie AC
%                 kończone przed wyjazdem, chłodzenie auta podłączonego
%                 do ładowarki, stały poziom ochrony lambda
%     LIFE_ADAPT  LIFE z pętlą SOH, która zmienia lambda
%     LIFE_PRO    LIFE_ADAPT z chłodzeniem postojowym z energii baterii,
%                 gdy auto stoi bez ładowarki
%   Warianty szybkiego ładowania:
%     MPC         LIFE, w którym prąd i temperaturę wyznacza sterowanie
%                 predykcyjne (mpc_charging), a limity LIFE są zabezpieczeniem
%     LIFE_ROB    LIFE z limitem anody odpornym na błąd R_an do 43%
%     LIFE_ADR    LIFE z limitem anody adaptowanym estymatą rezystancji
%                 (soc_ekf) i odpornym na pozostałe 10% błędu
%     MPC_ADR     MPC z limitem anody jak w LIFE_ADR
%
%   lambda od 0 do 1: 0 to największy komfort, 1 to największa ochrona baterii.

if nargin < 3, lambda = P.lambda0; end

cfg = struct('name', name, 'cool_mode', 2, 'cc_u', 0, 'ff', 0, 'derate', 0, ...
    'std_table', 0, 'taper', 1, 'plating', 0, 'precond', 0, ...
    'I_cap', P.I_dc_max, 'Vmax', P.V_max_cell, 'soc_ac', 0.9, 'jit', 0, ...
    'mpc', 0, 'adapt_R', 0, 'delta_an', 0, 'park_guard', 0, 'off_guard', 0, 'T_off_max', 99, 'T_park_max', 99, 'Tref_drive', 99, 'adaptive', 0, ...
    'lambda', NaN);

switch name
    case 'CC'
        cfg.cool_mode = 1; cfg.cc_u = 0.20;
    case 'PI'
        cfg.cool_mode = 2;
    case 'GS'
        cfg.cool_mode = 3;
    case 'GS_SAFE'
        cfg.cool_mode = 3; cfg.ff = 1; cfg.derate = 1;
    case {'STD_100', 'STD_90'}
        cfg.cool_mode = 2; cfg.derate = 1; cfg.std_table = 1;
        cfg.Tref_drive = 35;
        if strcmp(name, 'STD_100'), cfg.soc_ac = 1.0; else, cfg.soc_ac = 0.9; end
    case {'LIFE', 'LIFE_ADAPT', 'LIFE_PRO'}
        cfg.cool_mode = 3; cfg.ff = 1; cfg.derate = 1; cfg.taper = 0;
        cfg.plating = 1; cfg.precond = 1; cfg.jit = 1; cfg.park_guard = 1;
        cfg.adaptive = double(~strcmp(name, 'LIFE'));
        if strcmp(name, 'LIFE_PRO')
            cfg.off_guard = 1; cfg.T_off_max = P.T_off_max;
        end
        cfg = apply_lambda(P, cfg, lambda);
    case {'MPC', 'LIFE_ROB', 'LIFE_ADR', 'MPC_ADR'}
        cfg = strategy_config(P, 'LIFE', lambda);
        cfg.name = name;
        cfg.mpc = double(startsWith(name, 'MPC'));
        cfg.adapt_R = double(endsWith(name, '_ADR'));
        if strcmp(name, 'LIFE_ROB'), cfg.delta_an = P.delta_an_rob; end
        if cfg.adapt_R, cfg.delta_an = P.delta_an_adr; end
    otherwise
        error('strategy_config:unknown', 'Nieznana strategia: %s', name);
end
end
