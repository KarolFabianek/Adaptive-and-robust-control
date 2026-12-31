function est = sensor_step(P, est, I_cell, V_cell, Tc_hat, SOH_hat, dt)
%SENSOR_STEP  Pomiar prądu i napięcia ogniwa oraz jeden krok estymatora SOC.
s = est.s;
n = randn(est.rs, 1, 2); p = rand(est.rs);
I_m = I_cell*(1 + s.gain_I) + (s.off_I + s.sig_I*n(1))/P.np;
V_m = V_cell + s.off_V + s.sig_V*n(2) + 0.05*((p < s.p_out/2) - (p > 1 - s.p_out/2));
est.I_m = I_m; est.V_m = V_m;
if strcmp(s.type, 'CC')
    x = est.E.x;
    [~, R1] = cell_resistance(P, Tc_hat, x(1), SOH_hat);
    a = exp(-dt/P.tau1);
    x(1) = min(max(x(1) + I_m*dt/(3600*P.Q_cell_Ah*SOH_hat), 0), 1);
    x(2) = a*x(2) + R1*(1 - a)*I_m;
    est.E.x = x;
else
    est.E = soc_ekf(P, est.E, I_m, V_m, Tc_hat, SOH_hat, dt);
end
end
