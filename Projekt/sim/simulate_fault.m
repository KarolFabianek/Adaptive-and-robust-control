function [r, L] = simulate_fault(P, Pc, ctrl, o)
%SIMULATE_FAULT  Szybkie ładowanie z awarią układu chłodzenia w trakcie sesji.
%
%   [r, L] = simulate_fault(P, Pc, ctrl, o)
%     P, Pc   obiekt i model nominalny znany regulatorowi
%     ctrl    'GS', 'GS_SAFE', 'SMC' albo 'ADAPT'
%     o       Ta, T0, soc0, soc1, t_fault [s], theta (sprawność po awarii),
%             noise (odchylenie pomiaru Ts [K]), seed
%   L = [t, I, u, Tc, Ts, theta, theta_hat, alarm, SOC]
d = struct('Ta', 35, 'T0', 30, 'soc0', 0.2, 'soc1', 0.8, 't_fault', 300, 'theta', 0.4, 'noise', 0.05, 'seed', 1);
for f = fieldnames(d)'
    if ~isfield(o, f{1}), o.(f{1}) = d.(f{1}); end
end
rs = RandStream('mt19937ar', 'Seed', o.seed);
base = 'GS_SAFE';
if strcmp(ctrl, 'GS'), base = 'GS'; end
cfg = strategy_config(P, base);
Pf = P; Pf.Gcool = o.theta*P.Gcool; Pf.Qcool_max = o.theta*P.Qcool_max;
st = init_state(o.T0, o.soc0, 1);
D = cooling_diagnosis(Pc);
dt = 1; n = 7200; L = nan(n, 9);
for k = 1:n
    x = st.x; soc = x(3);
    Tsm = x(2) + o.noise*randn(rs);
    I = charge_controller(Pc, cfg, true, soc, o.soc1, st.Tc_hat, x(4), 1, dt);
    Pk = Pc;
    if strcmp(ctrl, 'ADAPT')
        I = min(I, current_governor(Pc, D.theta, st.Tc_hat, soc, o.soc1, 1, o.Ta, 36));
        Pk.Kp = Pc.Kp/D.theta; Pk.Ki = Pc.Ki/D.theta; Pk.ff_gain = Pc.ff_gain/D.theta;
    end
    [R0, R1] = cell_resistance(Pc, st.Tc_hat, soc, 1);
    Qh = P.ns*P.np*(I/P.np)^2*(R0 + R1);
    if strcmp(ctrl, 'SMC')
        u = smc_controller(Pc, Tsm, st.Tc_hat, Qh, Pc.Tref_charge, o.Ta);
    else
        [u, st.z] = thermal_controller(Pk, cfg, st.z, st.Tc_hat, Tsm, Qh, Pc.Tref_charge, -Inf, dt);
    end
    if k*dt > o.t_fault, Pr = Pf; th = o.theta; else, Pr = P; th = 1; end
    st.x = pack_step(Pr, x, I, u, o.Ta, dt, 1);
    st.Tc_hat = core_observer(Pc, st.Tc_hat, Tsm, Qh, dt);
    D = cooling_diagnosis(Pc, D, u, Tsm, st.Tc_hat, o.Ta, dt);
    L(k, :) = [k*dt, I, u, st.x(1), st.x(2), th, D.theta, D.alarm, st.x(3)];
    if st.x(3) >= o.soc1 - 1e-4, break, end
end
L = L(1:k, :);
ka = find(L(:, 8) > 0, 1);
r = struct('Tc_max', max(L(:, 4)), 't_min', k*dt/60, 'min_above_365', nnz(L(:, 4) > 36.5)*dt/60, ...
    'min_above_40', nnz(L(:, 4) > P.T_lim)*dt/60, 'theta_hat', L(end, 7), 't_detect_s', NaN, 'false_alarm', false);
if ~isempty(ka)
    r.t_detect_s = L(ka, 1) - o.t_fault;
    r.false_alarm = L(ka, 1) <= o.t_fault;
end
end
