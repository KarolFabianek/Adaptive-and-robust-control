function sb = bench_blocks_params(ctrl, theta)
%BENCH_BLOCKS_PARAMS  Zmienne modelu blokowego btms_regulatory w przestrzeni roboczej.
%
%   sb = bench_blocks_params(ctrl, theta)
%     ctrl   'PI', 'GS', 'GS_FF', 'LQI', 'HINF', 'SMC' albo 'MRAC' (domyślnie)
%     theta  sprawność chłodzenia po awarii w 120. minucie, domyślnie 0,6
%   Tworzy struktury P (parametry pakietu) i sb (nastawy regulatorów i przebieg
%   próby, takie same jak w bench_scenario).
if nargin < 1 || isempty(ctrl), ctrl = 'MRAC'; end
if nargin < 2 || isempty(theta), theta = 0.6; end
root = fileparts(fileparts(mfilename('fullpath')));
addpath(root); bms_setup;
P = bms_params(); D = design_regulators(P);
nr = struct('PI', 1, 'GS', 1, 'GS_FF', 1, 'LQI', 2, 'HINF', 2, 'SMC', 3, 'MRAC', 4);
if ~isfield(nr, ctrl), error('bench_blocks_params:ctrl', 'Nieznany regulator: %s', ctrl); end
sb.ctrl = ctrl; sb.nr = nr.(ctrl); sb.theta = theta;
sb.Ta = 25; sb.T0 = 30; sb.tau = 15; sb.t_stop = 3*3600;
% PI i GS: harmonogram k(rho), sprzężenie w przód tylko w GS_FF
sb.rho_bp = -10:0.02:60;
if strcmp(ctrl, 'PI')
    sb.k_tab = ones(size(sb.rho_bp));
else
    sb.k_tab = min(P.gs_max, max(P.gs_min, P.rho0./max(sb.rho_bp, P.rho0/P.gs_max)));
end
sb.ff = strcmp(ctrl, 'GS_FF')*P.ff_gain/P.Qcool_max;
% Sprzężenie od stanu
sb.K = D.lqi.K;
if strcmp(ctrl, 'HINF'), sb.K = D.hinf.K; end
% MRAC
sb.KL = D.lqi.K; sb.PB = D.mrac.PB; sb.gam = D.mrac.gam;
sb.th_min = D.mrac.th_min; sb.th_max = D.mrac.th_max;
assignin('base', 'P', P);
assignin('base', 'sb', sb);
end
