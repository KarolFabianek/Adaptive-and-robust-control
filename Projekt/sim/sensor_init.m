function est = sensor_init(P, soc0, sensor)
%SENSOR_INIT  Czujniki BMS i estymator SOC do symulacji w pętli zamkniętej.
%
%   est = sensor_init(P, soc0, sensor), pola struktury sensor (opcjonalne):
%     type      'EKF_AR' (domyślnie), 'EKF' albo 'CC' (całkowanie prądu)
%     e_soc     błąd początkowej estymaty SOC [-] (0)
%     off_I     przesunięcie czujnika prądu pakietu [A] (0)
%     gain_I    względny błąd wzmocnienia czujnika prądu [-] (0)
%     sig_I     szum prądu pakietu [A] (0,5)
%     off_V     przesunięcie pomiaru napięcia ogniwa [V] (0)
%     sig_V     szum napięcia ogniwa [V] (0,002)
%     p_out     udział próbek odstających o amplitudzie 50 mV [-] (0)
%     seed      ziarno szumu (1)
d = struct('type', 'EKF_AR', 'e_soc', 0, 'off_I', 0, 'gain_I', 0, 'sig_I', 0.5, ...
    'off_V', 0, 'sig_V', 0.002, 'p_out', 0, 'seed', 1);
f = fieldnames(d);
for k = 1:numel(f)
    if ~isfield(sensor, f{k}), sensor.(f{k}) = d.(f{k}); end
end
est.s = sensor;
est.rs = RandStream('mt19937ar', 'Seed', sensor.seed);
s0 = min(max(soc0 + sensor.e_soc, 0), 1);
if strcmp(sensor.type, 'CC')
    est.E = struct('type', 'CC', 'x', [s0; 0; 0; 1], 'C', zeros(4), 'nu', 0, 'S', 0);
else
    est.E = soc_ekf_init(P, s0, sensor.type);
end
end
