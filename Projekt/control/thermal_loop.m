function R = thermal_loop(P, rho, gs, w, u0, Q)
%THERMAL_LOOP  Pętla chłodzenia zlinearyzowana w punkcie pracy rho = Ts - Tchill.
%
%   R = thermal_loop(P, rho, gs, w)            gs = 0 stały PI, gs = 1 gain scheduling
%   R = thermal_loop(P, rho, gs, w, u0, Q)     u0 punkt pracy sterowania (0,3),
%                                              Q skok strat cieplnych [W] do odpowiedzi
%   Stan obiektu [Tc; Ts], wejście u, zakłócenie Qgen. Analiza bez Control System Toolbox.
%     R.L       transmitancja pętli otwartej L(jw) dla pulsacji w [rad/s]
%     R.wc      pulsacja odcięcia [rad/s], R.pm zapas fazy [°]
%     R.Acl     macierz układu zamkniętego, stan [Tc; Ts; z]
%     R.Bd      wejście zakłócenia Qgen w układzie zamkniętym
%     R.t, R.y  odpowiedź Tc [K] na skok Q (tylko gdy podano Q)
if nargin < 5 || isempty(u0), u0 = 0.3; end
A = [-P.Gcs/P.Cc, P.Gcs/P.Cc;
      P.Gcs/P.Cs, -(P.Gcs + P.Gamb + P.Gcool*u0)/P.Cs];
B = [0; -P.Gcool*rho/P.Cs];
[R.Kp, R.Ki, R.k] = gs_gains(P, P.T_chill + rho, gs);
R.L = zeros(size(w));
for k = 1:numel(w)
    G = -[1 0]*((1i*w(k)*eye(2) - A)\B);    % wzmocnienie od u do -Tc
    R.L(k) = (R.Kp + R.Ki/(1i*w(k)))*G;
end
[R.wc, R.pm] = crossover(w, R.L);
R.Acl = [A + B*[R.Kp 0], B; [R.Ki 0], 0];
R.Bd = [1/P.Cc; 0; 0];
if nargin >= 6
    [R.peak, R.t_rec, R.t, R.y] = dist_step(R.Acl, R.Bd, Q);
end
end

function [wc, pm] = crossover(w, L)
% Pulsacja, przy której |L| = 1, i zapas fazy (interpolacja logarytmiczna)
m = abs(L);
k = find(m(1:end-1) >= 1 & m(2:end) < 1, 1);
if isempty(k), wc = NaN; pm = NaN; return, end
f = log(m(k))/(log(m(k)) - log(m(k+1)));
wc = exp(log(w(k)) + f*(log(w(k+1)) - log(w(k))));
Lc = L(k) + f*(L(k+1) - L(k));
pm = 180 + angle(Lc)*180/pi;
end

function [peak, t_rec, t, y] = dist_step(Acl, Bd, Q)
% Odpowiedź skokowa na zakłócenie Q [W], dyskretyzacja dokładna (expm)
dt = 5; t = (0:dt:4*3600)'; n = numel(t);
Ad = expm(Acl*dt);
Bdd = Acl\((Ad - eye(size(Ad)))*Bd);
x = zeros(size(Acl, 1), 1); y = zeros(n, 1);
for k = 2:n
    x = Ad*x + Bdd*Q;
    y(k) = x(1);
end
[peak, kp] = max(y);
kr = find(y(kp:end) <= 0.1*peak, 1);
if isempty(kr), t_rec = NaN; else, t_rec = t(kp + kr - 1); end
end
