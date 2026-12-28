function sh = soh_blocks_params(strategy, climate, age, bias, years, seed)
%SOH_BLOCKS_PARAMS  Zmienne modelu blokowego btms_10_lat w przestrzeni roboczej.
%
%   sh = soh_blocks_params(strategy, climate, age, bias, years, seed)
%     strategy  'STD_100', 'STD_90', 'LIFE', 'LIFE_ADAPT' albo 'LIFE_PRO' (domyślnie)
%     climate   'opole', 'madryt' albo 'dubaj' (domyślnie)
%     age       mnożnik szybkości starzenia, domyślnie 1
%     bias      względny błąd czujnika prądu, domyślnie 0
%     years     horyzont [lata], domyślnie 10
%     seed      ziarno szumu pomiaru pojemności, domyślnie 1
if nargin < 1 || isempty(strategy), strategy = 'LIFE_PRO'; end
if nargin < 2 || isempty(climate), climate = 'dubaj'; end
if nargin < 3 || isempty(age), age = 1; end
if nargin < 4 || isempty(bias), bias = 0; end
if nargin < 5 || isempty(years), years = 10; end
if nargin < 6 || isempty(seed), seed = 1; end
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root); bms_setup;
P = bms_params(); cfg = strategy_config(P, strategy); L = soh_load_tables(strategy, climate);
sh = struct('strategy', strategy, 'climate', climate, 'age', age, 'bias', bias, 'adaptive', cfg.adaptive);
sh.n = round(12*years);
sh.lambda0 = P.lambda0;
sh.lam_bp = L.lam; sh.soh_bp = L.soh;
sh.S_cal = L.S(:, :, :, 1); sh.S_cyc = L.S(:, :, :, 2); sh.S_pl = L.S(:, :, :, 3);
sh.E = L.E; sh.T = L.T;
rs = RandStream('mt19937ar', 'Seed', seed);
sh.noise = [(0:sh.n - 1)', P.sigma_soh_meas*randn(rs, sh.n, 1)];
sh.soc_ac0 = cfg.soc_ac;
assignin('base', 'P', P);
assignin('base', 'sh', sh);
end
