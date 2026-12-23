function SOH_meas = capacity_estimator(P, SOH, rs, sensor)
%CAPACITY_ESTIMATOR  Miesięczny pomiar pojemności baterii w BMS.
%
%   SOH_meas = capacity_estimator(P, SOH, rs, [])      pomiar idealny z szumem
%   SOH_meas = capacity_estimator(P, SOH, rs, sensor)  pomiar z ładunku i OCV
%
%   Pomiar idealny: SOH + szum o odchyleniu P.sigma_soh_meas.
%
%   Pomiar z ładunku i OCV (Plett 2015, tom II, rozdz. 4): w każdym oknie
%   ładowania BMS odczytuje OCV po postoju przed i po ładowaniu, zamienia je
%   na SOC przez odwróconą charakterystykę OCV(SOC) i liczy
%       Q = całka(I_pomiar dt)/(SOC_2 - SOC_1).
%   Pola struktury sensor:
%     n_win    liczba okien w miesiącu
%     soc1     SOC przed ładowaniem
%     soc2     SOC po ładowaniu
%     sigma_U  odchylenie pomiaru napięcia [V]
%     bias_I   względny błąd wzmocnienia czujnika prądu [-]
%     sigma_I  odchylenie błędu całki prądu w jednym oknie [-]
%   Wynik to średnia z okien. Błąd wzmocnienia czujnika prądu przenosi się
%   na pomiar wprost, bo uśrednianie usuwa tylko błędy losowe.
if isempty(sensor)
    SOH_meas = SOH + P.sigma_soh_meas*randn(rs);
    return
end
U1 = ocv_nmc(P, sensor.soc1) + sensor.sigma_U*randn(rs, sensor.n_win, 1);
U2 = ocv_nmc(P, sensor.soc2) + sensor.sigma_U*randn(rs, sensor.n_win, 1);
dsoc_est = soc_from_ocv(P, U2) - soc_from_ocv(P, U1);
gain = 1 + sensor.bias_I + sensor.sigma_I*randn(rs, sensor.n_win, 1);
Q_rel = gain*(sensor.soc2 - sensor.soc1)./dsoc_est;
SOH_meas = SOH*mean(Q_rel);
end

function soc = soc_from_ocv(P, U)
soc = arrayfun(@(u) lin_interp(P.ocv_v, P.ocv_soc, u), U);
end
