function D = design_regulators(P, w)
%DESIGN_REGULATORS  Synteza regulatorów chłodzenia LQI, H-nieskończoność i MRAC.
%
%   D = design_regulators(P)      wagi domyślne
%   D = design_regulators(P, w)   w: pola do zmiany w strukturze wag
%
%   Stan x = [Tc - Tref; Ts - Tref; z], gdzie dz/dt = Tc - Tref, wejście u.
%   Obiekt zlinearyzowany w punkcie rho = Ts - Tchill = 9 K, u0 = 0,5.
%     D.lqi    dyskretny LQR z całkowaniem, wagi według reguły Brysona
%     D.hinf   sprzężenie od stanu H-nieskończoność dla niepewności wzmocnienia
%              chłodzenia ±67% i przewodności Gcs ±20%, skalowanie D
%     D.mrac   model odniesienia i prawo adaptacji z funkcji Lapunowa
%   Równania Riccatiego rozwiązują riccati_dare i riccati_care, bez toolboxów.
W = struct('rho', 9, 'u0', 0.5, 'dt', 1, ...
    'Tc_max', 0.5, 'z_max', 60, 'u_max', 0.25, ...      % LQI: dopuszczalne odchyłki
    'r_gain', 0.67, 'r_Gcs', 0.20, 'Q_dist', 1000, ... % H-inf: niepewność i zakłócenie
    'h_Tc', 3, 'h_z', 400, 'h_u', 2, ...
    'gam', 0.025);                                     % MRAC: szybkość adaptacji
if nargin > 1
    for f = fieldnames(w)', W.(f{1}) = w.(f{1}); end
end
A = [-P.Gcs/P.Cc, P.Gcs/P.Cc, 0
      P.Gcs/P.Cs, -(P.Gcs + P.Gamb + P.Gcool*W.u0)/P.Cs, 0
      1, 0, 0];
B = [0; -P.Gcool*W.rho/P.Cs; 0];
E = [1/P.Cc; 0; 0];                          % wejście strat cieplnych
D = struct('A', A, 'B', B, 'E', E, 'W', W);

%% LQI
M = expm([A, B; zeros(1, 4)]*W.dt);          % dyskretyzacja ZOH
Ad = M(1:3, 1:3); Bd = M(1:3, 4);
Q = diag([1/W.Tc_max^2, 0, 1/W.z_max^2]); R = 1/W.u_max^2;
[K, X, n, dX] = riccati_dare(Ad, Bd, Q, R);
D.lqi = struct('K', K, 'X', X, 'n_iter', n, 'dX', dX, 'Ad', Ad, 'Bd', Bd, 'Q', Q, 'R', R, ...
    'rho_min', sqrt(R/(R + Bd'*X*Bd)));      % najmniejsza odległość L od punktu -1

%% H-nieskończoność
% Kanały: 1 niepewność wzmocnienia, 2 niepewność Gcs, 3 straty cieplne i jakość.
% Skalowanie d1, d2 zmniejsza konserwatyzm, bo niepewność ma znaną strukturę.
f = @(q) hinf_gamma(A, B, E, P, W, exp(q));
q = fminsearch(f, log([1 1]), optimset('TolX', 1e-3, 'TolFun', 1e-4, 'Display', 'off'));
[g_min, d] = deal(f(q), exp(q));
gam = max(1, 1.02*g_min);                    % gamma <= 1 gwarantuje odporność dla całego zbioru
[B1, C1, D12] = hinf_plant(B, E, P, W, d);
X = riccati_care(A, B/(D12'*D12)*B' - B1*B1'/gam^2, C1'*C1);
D.hinf = struct('K', (D12'*D12)\(B'*X), 'X', X, 'gamma_min', g_min, 'gamma', gam, 'd', d, ...
    'B1', B1, 'C1', C1, 'D12', D12);

%% MRAC: regulator bazowy LQI, model odniesienia to pakiet nominalny z LQI
% u = (1 - th) u_LQI, dth/dt = gam u_LQI e'PB, e = x - x_m, Am'P + P Am = -Qm.
% Funkcja Lapunowa V = e'Pe + eta (th - th*)^2/gam ma pochodną -e'Qm e,
% gdzie eta to sprawność chłodzenia względem nominalnej, a th* = 1 - 1/eta.
Am = A - B*D.lqi.K;
Qm = diag([1, 1, 1e-4]);
I = eye(3);
Pm = reshape(-(kron(I, Am') + kron(Am', I))\Qm(:), 3, 3);
D.mrac = struct('Am', Am, 'P', (Pm + Pm')/2, 'PB', Pm*B, 'gam', W.gam, ...
    'th_min', -5, 'th_max', 0.4);            % sprawność od 0,17 do 1,67 nominalnej
end

function g = hinf_gamma(A, B, E, P, W, d)
% Najmniejsza gamma, dla której równanie Riccatiego ma rozwiązanie (bisekcja)
[B1, C1, D12] = hinf_plant(B, E, P, W, d);
S2 = B/(D12'*D12)*B'; lo = 0; hi = 1;
while true
    [~, ok] = riccati_care(A, S2 - B1*B1'/hi^2, C1'*C1);
    if ok, break, end
    lo = hi; hi = 2*hi;
    if hi > 1e6, g = hi; return, end
end
while hi - lo > 1e-4*hi
    g = (lo + hi)/2;
    [~, ok] = riccati_care(A, S2 - B1*B1'/g^2, C1'*C1);
    if ok, hi = g; else, lo = g; end
end
g = hi;
end

function [B1, C1, D12] = hinf_plant(B, E, P, W, d)
B1 = [B*W.r_gain/d(1), W.r_Gcs*P.Gcs*[-1/P.Cc; 1/P.Cs; 0]/d(2), E*W.Q_dist];
C1 = [0 0 0; d(2)*[1 -1 0]; 1/W.h_Tc 0 0; 0 0 1/W.h_z; 0 0 0];
D12 = [d(1); 0; 0; 0; 1/W.h_u];
end
