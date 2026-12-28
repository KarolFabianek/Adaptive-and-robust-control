function M = bench_metrics(L, sc)
%BENCH_METRICS  Wskaźniki próby stanowiskowej, po jednej wartości na pakiet.
%
%   M.rms_load    RMS uchybu Tc od 20. do 90. minuty (skoki strat) [K]
%   M.peak_load   największy uchyb w tym samym czasie [K]
%   M.peak_fault  największy uchyb od 120. do 150. minuty (awaria) [K]
%   M.t_settle    czas dojścia do +-0,3 K po zmianie Tref, pierwszy pakiet [min]
%   M.activity    suma |du| na godzinę
%   M.saturated   udział czasu z u > 0,99 [%]
m = sc.t/60; E = L.Tc - sc.Tref;
wl = m > 20 & m <= 90; wf = m > 120 & m <= 150;
M.rms_load = sqrt(mean(E(wl, :).^2));
M.peak_load = max(abs(E(wl, :)));
M.peak_fault = max(abs(E(wf, :)));
k = find(m > 90 & m <= 120 & abs(E(:, 1)) > 0.3, 1, 'last');
M.t_settle = m(k) - 90;
M.activity = sum(abs(diff(L.u)))/(m(end)/60);
M.saturated = 100*mean(L.u > 0.99);
end
