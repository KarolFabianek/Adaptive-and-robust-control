function E = soc_ekf(P, E, I_meas, V_meas, Tc, SOH, dt)
%SOC_EKF  Jeden krok rozszerzonego filtru Kalmana dla ogniwa 1RC.
%
%   E = soc_ekf(P, E, I_meas, V_meas, Tc, SOH, dt)
%     I_meas  zmierzony prąd ogniwa [A], dodatni przy ładowaniu
%     V_meas  zmierzone napięcie ogniwa [V]
%     Tc      temperatura rdzenia z obserwatora [°C]
%     SOH     pojemność względna znana BMS
%
%   Stan x = [SOC; V1; b; r]: b to przesunięcie czujnika prądu [A], a r to
%   mnożnik rezystancji względem modelu (starzenie, błąd temperatury):
%       I     = I_meas - b
%       V     = OCV(SOC) + V1 + r R0(T, SOC) I
%       SOC+  = SOC + I dt/(3600 Q SOH)
%       V1+   = a V1 + r R1(T, SOC) (1 - a) I,   a = exp(-dt/tau1)
%   Kolejność: korekta pomiarem z chwili k, potem predykcja na chwilę k+1.
%   W typie 'EKF' stany b i r są zamrożone (b = 0, r = 1).
%
%   Adaptacja: wariancja pomiaru R = max(R_nom, C_inn - H C H') z filtrowanej
%   mocy innowacji (Mehra 1970, Mohamed i Schwarz 1999). Odporność: innowacja
%   większa niż 3 odchylenia dostaje wagę Hubera.
n = E.n; k = 1:n;
x = E.x;
I = I_meas - x(3);
[R0, R1] = cell_resistance(P, Tc, x(1), 1);
R0 = R0*(1 + P.gamma_R*(1 - SOH)); R1 = R1*(1 + P.gamma_R*(1 - SOH));

%% Korekta
H = [ocv_slope(P, x(1)), 1, -x(4)*R0, R0*I];
C = E.C(k, k); H = H(k);
nu = V_meas - (ocv_nmc(P, x(1)) + x(2) + x(4)*R0*I);
S = H*C*H' + E.R;
if E.robust
    w = max(1, abs(nu)/(P.ekf.huber*sqrt(S)));
    S = H*C*H' + E.R*w^2;
    nu_c = sign(nu)*min(abs(nu), P.ekf.huber*sqrt(S));
    E.c_inn = E.c_inn + dt/P.ekf.T_inn*(nu_c^2 - E.c_inn);
end
K = C*H'/S;
x(k) = x(k) + K*nu;
A = eye(n) - K*H;
C = A*C*A' + K*(S - H*C*H')*K';                  % postać Josepha, zawsze C >= 0
if E.robust, E.R = max(E.R_nom, E.c_inn - H*C*H'); end
x(1) = min(max(x(1), 0), 1);
x(4) = min(max(x(4), 0.4), 3);
E.nu = nu; E.S = S;

%% Predykcja
a = exp(-dt/P.tau1); q = dt/(3600*P.Q_cell_Ah*SOH);
I = I_meas - x(3);
F = [1 0 -q 0; 0 a -x(4)*R1*(1 - a) R1*(1 - a)*I; 0 0 1 0; 0 0 0 1];
F = F(k, k);
x(1) = min(max(x(1) + q*I, 0), 1);
x(2) = a*x(2) + x(4)*R1*(1 - a)*I;
E.x = x;
E.C(k, k) = F*C*F' + E.Q(k, k)*dt;
end

function s = ocv_slope(P, soc)
% Pochodna charakterystyki OCV z różnicy centralnej o szerokości 4% SOC
h = 0.02;
a = max(soc - h, 0); b = min(soc + h, 1);
s = (ocv_nmc(P, b) - ocv_nmc(P, a))/(b - a);
end
