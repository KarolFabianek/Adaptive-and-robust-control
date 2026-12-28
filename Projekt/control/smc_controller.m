function u = smc_controller(P, Ts, Tc_hat, Qgen_hat, Tref, Ta)
%SMC_CONTROLLER  Odporny regulator ślizgowy chłodzenia z warstwą graniczną.
%
%   Powierzchnia ślizgowa: s = Ts - Ts_ref, Ts_ref = Tref - Qgen/Gcs.
%   u = u_eq + K sat(s/fi). Człon u_eq wynika z modelu nominalnego, a człon
%   przełączający pokrywa spadek sprawności chłodzenia do theta, gdy
%   K > (1/theta - 1) u_eq, o ile pozwala na to zakres u od 0 do 1.
K = 1; fi = 0.8;
s = Ts - (Tref - Qgen_hat/P.Gcs);
q0 = max(min(P.Qcool_max, P.Gcool*(Ts - P.T_chill)), 500);
u_eq = (P.Gcs*(Tc_hat - Ts) - P.Gamb*(Ts - Ta))./q0;
u = min(1, max(0, u_eq + K*min(1, max(-1, s/fi))));
end
