function sb = btms_blocks_params(Ta, strategy, SOH)
%BTMS_BLOCKS_PARAMS  Zmienne modelu blokowego btms_bloki w przestrzeni roboczej.
%
%   sb = btms_blocks_params(Ta, strategy, SOH)
%     Ta        temperatura otoczenia [°C], domyślnie 0
%     strategy  'LIFE' (domyślnie), 'GS_SAFE', 'GS', 'PI', 'STD_100' albo 'STD_90'
%     SOH       stan zdrowia baterii, domyślnie 1
%
%   Tworzy w przestrzeni roboczej strukturę P (parametry pakietu) i sb
%   (tablice charakterystyk oraz nastawy strategii). Charakterystyki
%   nieliniowe modelu, czyli OCV, potencjał anody, zależność rezystancji od
%   temperatury i harmonogram GS, są tablicowane na gęstej siatce, więc model
%   składa się wyłącznie ze standardowych bloków Simulinka.
if nargin < 1 || isempty(Ta), Ta = 0; end
if nargin < 2 || isempty(strategy), strategy = 'LIFE'; end
if nargin < 3 || isempty(SOH), SOH = 1; end
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
bms_setup;
P = bms_params();
cfg = strategy_config(P, strategy);
if cfg.cool_mode < 2
    error('btms_blocks_params:mode', 'Model blokowy obsługuje regulatory PI i GS, strategia %s ma inny tryb.', strategy);
end
big = 1e4;                                   % prąd [A] oznaczający brak ograniczenia
Qp = P.Q_pack_Ah*SOH;

sb.strategy = strategy;
sb.Ta = Ta; sb.T0 = Ta; sb.SOH = SOH;
sb.soc0 = 0.20; sb.soc_target = 0.80;
sb.t_stop = 7200;
sb.fA = 1 + P.gamma_R*(1 - SOH);             % wzrost rezystancji ze starzeniem
sb.Q_cell = P.Q_cell_Ah*SOH;

% Charakterystyki w funkcji temperatury
sb.T_bp = -40:0.25:90;
TK = sb.T_bp + 273.15; TrK = 298.15;
sb.fT  = min(max(exp(P.Ea_R/P.Rgas*(1./TK - 1/TrK)), 0.3), 12);
sb.fTa = min(max(exp(P.Ea_an/P.Rgas*(1./TK - 1/TrK)), 0.2), 60);
% Charakterystyki w funkcji SOC
sb.soc_bp = 0:0.0025:1;
sb.ocv = arrayfun(@(s) ocv_nmc(P, s), sb.soc_bp);
sb.Uan = arrayfun(@(s) anode_ocp(P, s), sb.soc_bp);
% Harmonogram GS k(rho), dla PI k = 1
sb.rho_bp = -10:0.02:60;
if cfg.cool_mode == 3
    sb.k_tab = arrayfun(@(r) min(P.gs_max, max(P.gs_min, P.rho0/max(r, P.rho0/P.gs_max))), sb.rho_bp);
else
    sb.k_tab = ones(size(sb.rho_bp));
end
% Nastawy regulatora temperatury
sb.Tref = P.Tref_charge;
sb.ff = cfg.ff*P.ff_gain/P.Qcool_max;
if cfg.precond, sb.T_heat = P.T_precond; else, sb.T_heat = -1e3; end
% Limity prądu ładowania
sb.I_cap = cfg.I_cap;
sb.Vmax = cfg.Vmax;
f = min(1, max(0, (sb.soc_bp - P.soc_taper)/(P.soc_dc_end - P.soc_taper)));
sb.I_prof = big + 0*sb.soc_bp;
if cfg.taper, sb.I_prof = P.I_dc_max*(1 - f) + P.I_taper*f; end
fT = min(1, max(0, (sb.T_bp - P.T_derate_start)/(P.T_derate_full - P.T_derate_start)));
sb.I_term = big + 0*sb.T_bp;
if cfg.derate, sb.I_term = P.I_dc_max - (P.I_dc_max - P.I_dc_derated)*fT; end
sb.I_std = big + 0*sb.T_bp;
if cfg.std_table, sb.I_std = arrayfun(@(T) lin_interp(P.std_T, P.std_C, T), sb.T_bp)*Qp; end
sb.plating = cfg.plating;

assignin('base', 'P', P);
assignin('base', 'sb', sb);
end
