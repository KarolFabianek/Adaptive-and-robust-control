function R = regulator_loop(P, D, ctrl, rho, w, d)
%REGULATOR_LOOP  Pętla otwarta regulatora liniowego z obserwatorem Tc, przecięta na wejściu u.
%
%   R = regulator_loop(P, D, ctrl, rho, w, d)
%     ctrl  'PI', 'GS', 'LQI' albo 'HINF'
%     rho   punkt pracy Ts - Tchill [K], w pulsacje [rad/s]
%     d     względne odchyłki [Gcs, Gcool, C, Gamb], domyślnie zera
%   Stan [Tc; Ts; Tc_hat; z]. R.L pętla L(jw), R.Ms szczyt wrażliwości,
%   R.wc pulsacja odcięcia [rad/s], R.delay zapas opóźnienia [s],
%   R.Tq moduł transmitancji od strat do Tc [K/W], R.pole największa część
%   rzeczywista biegunów układu zamkniętego.
if nargin < 6, d = zeros(1, 4); end
Gcs = P.Gcs*(1 + d(1)); Gco = P.Gcool*(1 + d(2));
Cc = P.Cc*(1 + d(3)); Cs = P.Cs*(1 + d(3)); Ga = P.Gamb*(1 + d(4));
A = [-Gcs/Cc, Gcs/Cc, 0, 0
      Gcs/Cs, -(Gcs + Ga + 0.5*Gco)/Cs, 0, 0
      0, P.Gcs/P.Cc, -P.Gcs/P.Cc, 0
      0, 0, 1, 0];
B = [0; -Gco*rho/Cs; 0; 0];
switch ctrl
    case 'LQI',  K = [0, D.lqi.K(2), D.lqi.K(1), D.lqi.K(3)];
    case 'HINF', K = [0, D.hinf.K(2), D.hinf.K(1), D.hinf.K(3)];
    otherwise
        [Kp, Ki] = gs_gains(P, P.T_chill + rho, strcmp(ctrl, 'GS'));
        K = [0, 0, -Kp, -Ki];
end
n = numel(w); R.L = zeros(1, n); R.Tq = zeros(1, n);
% Straty znane obserwatorowi: wchodzą do Tc i do Tc_hat
E = [1/Cc; 0; 1/P.Cc; 0]; Acl = A - B*K;
for k = 1:n
    s = 1i*w(k)*eye(4);
    R.L(k) = K*((s - A)\B);
    R.Tq(k) = abs([1 0 0 0]*((s - Acl)\E));
end
R.pole = max(real(eig(Acl)));
R.Ms = max([1, 1./abs(1 + R.L)]);            % |S| dąży do 1 dla dużych pulsacji
m = abs(R.L); k = find(m(1:end-1) >= 1 & m(2:end) < 1, 1, 'last');
R.wc = NaN; R.delay = NaN;
if ~isempty(k)
    a = log(m(k))/log(m(k)/m(k+1));
    R.wc = w(k)*(w(k+1)/w(k))^a;
    ph = angle(R.L(k) + a*(R.L(k+1) - R.L(k)));
    R.delay = mod(ph + pi, 2*pi)/R.wc;
end
end
