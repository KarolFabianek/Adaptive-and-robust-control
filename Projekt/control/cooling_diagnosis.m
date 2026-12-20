function d = cooling_diagnosis(P, d, u, Ts, Tc_hat, Ta, dt)
%COOLING_DIAGNOSIS  Estymacja sprawności chłodzenia metodą RLS i wykrywanie awarii.
%
%   d = cooling_diagnosis(P)                          stan początkowy
%   d = cooling_diagnosis(P, d, u, Ts, Tc_hat, Ta, dt)
%
%   Bilans powierzchni całkowany w oknie 10 s daje regresję y = theta*phi:
%     phi   ciepło, które odebrałby sprawny układ
%     y     ciepło odebrane naprawdę (z pomiaru Ts i estymaty Tc)
%   theta = 1 oznacza układ sprawny. Alarm: theta < 0,7 w trzech kolejnych oknach.
if nargin == 1
    d = struct('theta', 1, 'p', 0.05, 'phi', 0, 'q', 0, 'n', 0, 'Ts0', NaN, 'cnt', 0, 'alarm', false);
    return
end
if isnan(d.Ts0), d.Ts0 = Ts; end
d.phi = d.phi + dt*max(u, 0)*min(P.Qcool_max, P.Gcool*max(Ts - P.T_chill, 0));
d.q = d.q + dt*(P.Gcs*(Tc_hat - Ts) - P.Gamb*(Ts - Ta));
d.n = d.n + 1;
if d.n*dt < 10, return, end
phi = d.phi/1e4;
y = (d.q - P.Cs*(Ts - d.Ts0))/1e4;
if phi > 0.5                                    % bez chłodzenia brak informacji
    lam = 0.90;
    g = d.p*phi/(lam + phi^2*d.p);
    d.theta = min(1.3, max(0.05, d.theta + g*(y - d.theta*phi)));
    d.p = min(1, (1 - g*phi)*d.p/lam);
    if d.theta < 0.7, d.cnt = d.cnt + 1; else, d.cnt = 0; end
    d.alarm = d.alarm || d.cnt >= 3;
end
d.phi = 0; d.q = 0; d.n = 0; d.Ts0 = Ts;
end
