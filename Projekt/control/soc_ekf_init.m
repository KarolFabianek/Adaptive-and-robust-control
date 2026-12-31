function E = soc_ekf_init(P, soc0, type)
%SOC_EKF_INIT  Stan początkowy estymatora SOC (soc_ekf).
%
%   E = soc_ekf_init(P, soc0)          estymator adaptacyjny, 4 stany
%   E = soc_ekf_init(P, soc0, type)
%     type  'EKF'      klasyczny filtr: SOC i V1, stałe kowariancje
%           'EKF_AR'   filtr adaptacyjny i odporny: dodatkowo przesunięcie
%                      czujnika prądu b i mnożnik rezystancji r, wariancja
%                      pomiaru z innowacji, tłumienie pomiarów odstających
%     soc0  początkowa estymata SOC (może być błędna)
if nargin < 3, type = 'EKF_AR'; end
E.type = type;
E.n = 2 + 2*strcmp(type, 'EKF_AR');
E.robust = E.n == 4;
e = P.ekf;
E.x = [soc0; 0; 0; 1];
E.C = diag([e.s0_soc, e.s0_V1, e.s0_b, e.s0_r].^2);
E.Q = diag([e.q_soc, e.q_V1, e.q_b, e.q_r].^2);
E.R = e.sigma_V^2;
E.R_nom = E.R;
E.c_inn = E.R;
E.nu = 0;
E.S = E.R;
end
