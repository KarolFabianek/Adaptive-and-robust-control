function [ek, L] = ekf_blocks_params(r_scale, off_I, e_soc, Ta)
%EKF_BLOCKS_PARAMS  Zmienne modelu blokowego btms_estymator w przestrzeni roboczej.
%
%   ekf_blocks_params(r_scale, off_I, e_soc, Ta)
%     r_scale  rezystancja rzeczywista względem modelu (1,25)
%     off_I    przesunięcie czujnika prądu pakietu [A] (2)
%     e_soc    błąd początkowej estymaty SOC [-] (-0,15)
%     Ta       temperatura otoczenia [°C] (20)
%
%   Funkcja liczy przejazd skryptem simulate_estimation i zapisuje prąd,
%   temperaturę oraz szumy czujników jako sygnały wejściowe modelu. Ogniwo,
%   czujniki i filtr Kalmana liczą bloczki. L to wynik skryptu do porównania.
if nargin < 1, r_scale = 1.25; end
if nargin < 2, off_I = 2; end
if nargin < 3, e_soc = -0.15; end
if nargin < 4, Ta = 20; end
if ~exist('bms_params', 'file'), addpath(fileparts(fileparts(mfilename('fullpath')))); bms_setup(); end
P = bms_params(); gain_I = 0.005;
L = simulate_estimation(P, struct('r_scale', r_scale, 'Ta', Ta, 'seed', 3, ...
    'sensor', struct('e_soc', e_soc, 'off_I', off_I, 'gain_I', gain_I, 'p_out', 0.01)));
Ic = L.I/P.np;
ek.t_stop = L.t(end);
ek.I = [L.t, Ic];
ek.Tc = [L.t, L.Tc];
ek.Tc_hat = [L.t, L.Tc_hat];
ek.nI = [L.t, L.I_m - Ic*(1 + gain_I) - off_I/P.np];
ek.nV = [L.t, L.V_m - L.V];
ek.r_scale = r_scale; ek.off = off_I/P.np; ek.gain = 1 + gain_I; ek.soc0 = L.soc(1);
E = soc_ekf_init(P, L.soc(1) + e_soc, 'EKF_AR');
ek.x0 = E.x; ek.C0 = E.C; ek.Q = E.Q; ek.R0 = E.R;
ek.a = exp(-1/P.tau1); ek.q = 1/(3600*P.Q_cell_Ah);
% Macierz przejścia F = F0 + Fb r R1 + Fr R1 I
ek.F0 = [1 0 -ek.q 0; 0 ek.a 0 0; 0 0 1 0; 0 0 0 1];
ek.Fb = zeros(4); ek.Fb(2, 3) = -(1 - ek.a);
ek.Fr = zeros(4); ek.Fr(2, 4) = 1 - ek.a;
assignin('base', 'P', P); assignin('base', 'ek', ek);
end
