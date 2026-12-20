function I = current_governor(P, theta, Tc_hat, soc, soc_end, SOH_hat, Ta, Tc_max)
%CURRENT_GOVERNOR  Największy prąd [A], przy którym Tc osiągnie Tc_max dopiero na końcu ładowania.
%
%   Ciepło I^2 R może odebrać chłodzenie (Qs) i pojemność cieplna pakietu:
%     I^2 R = Qs + C (Tc_max - Tc)/t,   t = dSOC Q/I
%   Po podstawieniu powstaje równanie kwadratowe I^2 R - b I - Qs = 0.
%   Qs to bilans przy pełnym chłodzeniu o sprawności theta, liczony dla
%   temperatury w połowie między bieżącą a dopuszczalną.
Tm = 0.5*(min(Tc_hat, Tc_max) + Tc_max);
g = theta*P.Gcool;
Q = (g*(Tm - P.T_chill) + P.Gamb*(Tm - Ta))/(1 + (g + P.Gamb)/P.Gcs);
if g*(Tm - Q/P.Gcs - P.T_chill) > theta*P.Qcool_max
    Q = (theta*P.Qcool_max + P.Gamb*(Tm - Ta))/(1 + P.Gamb/P.Gcs);
end
Q = max(Q, 0);
[R0, R1] = cell_resistance(P, Tc_hat, soc, SOH_hat);
R = P.ns*(R0 + R1)/P.np;
b = P.C_total*(Tc_max - Tc_hat)/(max(soc_end - soc, 0.01)*P.Q_pack_Ah*SOH_hat*3600);
I = max(0, (b + sqrt(b^2 + 4*R*Q))/(2*R));
end
