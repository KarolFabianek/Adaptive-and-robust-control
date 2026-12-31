function [st, rec, S] = bms_step(P, Pc, cfg, st, seg, Ta, dt)
%BMS_STEP  Jeden krok układu zamkniętego: regulatory, obserwator, pakiet i starzenie.
%
%   [st, rec, S] = bms_step(P, Pc, cfg, st, seg, Ta, dt)
%     P     parametry obiektu (pakiet rzeczywisty, w Monte Carlo zaburzony)
%     Pc    parametry modelu znane regulatorowi (nominalne)
%     cfg   strategia (strategy_config)
%     st    stan: x = [Tc; Ts; SOC; V1], z (integrator), Tc_hat (obserwator),
%           guard_on (histereza chłodzenia na postoju), SOH (rzeczywiste),
%           SOH_hat (estymata używana przez regulator), charging (trwa
%           ładowanie AC), P_aux (moc układu termicznego z poprzedniego
%           kroku, w jeździe pobierana z baterii), est (estymator SOC
%           z modelem czujników, [] gdy regulator zna SOC), mpc (pamięć MPC)
%     seg   tryb pracy: seg.mode = 1 jazda, 2 ładowanie DC, 3 postój
%           z ładowarką, 4 postój bez ładowarki. Pola P_drive [W],
%           soc_target, charge_en (zgoda na ładowanie AC) i precond
%           (podgrzewanie przed szybkim ładowaniem).
%   rec = [I, u, Tc, Ts, SOC, V_cell, Q_gen, Q_act, P_aux, phi_an, f_pl, Tc_hat, bal,
%          Tc najcieplejszego modułu, Tc najzimniejszego modułu]
%   S   = [dt_eq, dFEC_eq, dQ_pl], przyrosty stresu starzenia, jeden wiersz
%         na moduł (P.n_mod wierszy)

x = st.x;
soc = x(3);
I = 0; u = 0; P_extra = 0;
T_heat = -Inf;
Tref = 99;
run_thermal = false;
soc_c = soc; V1_c = x(4); r_c = 1; r_sd = 0;
if ~isempty(st.est)
    soc_c = st.est.E.x(1); V1_c = st.est.E.x(2); r_c = st.est.E.x(4); r_sd = sqrt(st.est.E.C(4, 4));
end

switch seg.mode
    case 1  % jazda
        I = -(seg.P_drive + st.P_aux)/(P.ns*ocv_nmc(Pc, soc));
        if cfg.cool_mode >= 2
            run_thermal = true;
            Tref = cfg.Tref_drive;
            if seg.precond && cfg.precond
                Tref = min(Tref, P.Tref_charge - 2);
                T_heat = P.T_precond;
            end
        end
    case 2  % szybkie ładowanie DC
        Pl = Pc;
        if cfg.adapt_R      % rezystancja z estymatora zamiast z modelu
            Pl.R0_ref = r_c*Pc.R0_ref; Pl.R1_ref = r_c*Pc.R1_ref;
            Pl.R_an_ref = (r_c + 2*r_sd)*Pc.R_an_ref;   % górna granica przedziału ufności
        end
        I = charge_controller(Pl, cfg, true, soc_c, seg.soc_target, st.Tc_hat, V1_c, st.SOH_hat, dt);
        run_thermal = ~cfg.mpc;
        if cfg.mpc
            Pl.R_an_ref = (1 + cfg.delta_an)*Pl.R_an_ref;
            [I_mpc, u, st.mpc] = mpc_charging(Pl, cfg, st.mpc, [st.Tc_hat; x(2); soc_c; V1_c], seg.soc_target, st.SOH_hat, Ta, dt);
            % Gdy MPC wybiera prąd na granicy, prąd podąża za bieżącym limitem LIFE
            if st.mpc.fresh, st.mpc.ride = I_mpc > 0.97*I; end
            if ~st.mpc.ride, I = min(I, I_mpc); end
        end
        Tref = P.Tref_charge;
        if cfg.precond
            T_heat = P.T_precond;
        end
    case 3  % postój z wtyczką (dom): ładowanie AC + ochrona termiczna
        if seg.charge_en
            I = charge_controller(Pc, cfg, false, soc_c, seg.soc_target, st.Tc_hat, V1_c, st.SOH_hat, dt);
        end
        if cfg.park_guard
            if st.guard_on
                st.guard_on = st.Tc_hat > cfg.T_park_max - 1;
            else
                st.guard_on = st.Tc_hat > cfg.T_park_max + 1;
            end
            if st.guard_on
                u = 0.5;
                P_extra = P.P_standby;
            end
        end
    otherwise % postój bez ładowarki, chłodzenie tylko z energii baterii
        if cfg.off_guard
            if st.guard_on
                st.guard_on = st.Tc_hat > cfg.T_off_max - 1;
            else
                st.guard_on = st.Tc_hat > cfg.T_off_max + 1;
            end
            if st.guard_on && soc > P.soc_off_min
                u = 0.5;
                P_extra = P.P_standby;
                Q_est = min(Pc.Qcool_max*u, Pc.Gcool*u*max(x(2) - Pc.T_chill, 0));
                I = -(Pc.P_pump*u^3 + Q_est/Pc.COP + P_extra)/(P.ns*ocv_nmc(Pc, soc));
            end
        end
end

% Straty cieplne estymowane przez regulator (stan ustalony, R0 + R1)
[R0c, R1c] = cell_resistance(Pc, st.Tc_hat, soc_c, st.SOH_hat);
Qgen_hat = P.ns*P.np*(I/P.np)^2*(R0c + R1c)*r_c;

if run_thermal
    if cfg.cool_mode == 1 && seg.mode == 2
        u = cfg.cc_u;
    elseif cfg.cool_mode == 1
        u = 0;
    else
        [u, st.z] = thermal_controller(Pc, cfg, st.z, st.Tc_hat, x(2), Qgen_hat, Tref, T_heat, dt);
    end
end

[x_next, y] = pack_step(P, x, I, u, Ta, dt, st.SOH);
st.Tc_hat = core_observer(Pc, st.Tc_hat, x_next(2), Qgen_hat, dt);
Tm = 0.5*(x(1) + x_next(1));
if ~isempty(st.est)
    st.est = sensor_step(Pc, st.est, y(6), y(1), st.Tc_hat, st.SOH_hat, dt);
end
if P.n_mod > 1
    dir = 1;
    if P.flow_rev_s > 0
        st.t_flow = st.t_flow + dt*(y(3) ~= 0);
        dir = 1 - 2*mod(floor(st.t_flow/P.flow_rev_s), 2);
    end
    % Odchyłki modułów dążą do stanu ustalonego ze stałą czasową modułu
    d_ss = module_offsets(P, y(3), dir);
    tau = P.C_total/(P.Gcool*abs(u) + P.Gamb);
    st.dmod = d_ss + (st.dmod - d_ss)*exp(-dt/tau);
    d = st.dmod;
    S = zeros(P.n_mod, 3);
    for k = 1:P.n_mod
        [~, ~, R_an] = cell_resistance(P, x(1) + d(k), soc, st.SOH);
        [~, f_pl] = anode_plating(P, soc, y(6), R_an);
        S(k, :) = aging_stress(P, Tm + d(k), soc, y(6), f_pl, dt);
    end
else
    d = 0;
    S = aging_stress(P, Tm, soc, y(6), y(7), dt);
end
st.x = x_next;
st.P_aux = y(4) + P_extra;

rec = [I, u, x_next(1), x_next(2), x_next(3), y(1), y(2), y(3), y(4) + P_extra, ...
       y(5), y(7), st.Tc_hat, y(8), x_next(1) + max(d), x_next(1) + min(d)];
end
