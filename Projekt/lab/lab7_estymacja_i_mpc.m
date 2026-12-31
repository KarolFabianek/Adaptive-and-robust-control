%% LAB 7. Estymacja stanu, odporny limit anody i sterowanie predykcyjne
% Sterowanie adaptacyjne i odporne, BTMS. Karol Fabianek, Paweł Fortuna
%
% Cel: oszacować SOC i rezystancję z zaszumionych pomiarów, użyć estymaty
% w limicie prądu, a potem porównać reguły LIFE ze sterowaniem predykcyjnym.
% Uruchamiaj sekcje po kolei (Ctrl+Enter) i zmieniaj liczby oznaczone ZMIEŃ.

%% 1. Trzy estymatory SOC
if ~exist('bms_setup', 'file'), cd('..'); end
bms_setup;
P = bms_params(); S = plot_style();
o = struct('r_scale', 1.25, 'Ta', 20, 'sensor', struct('e_soc', -0.15, 'off_I', 2, 'p_out', 0.01));   % ZMIEŃ: błędy
L = simulate_estimation(P, o);
nm = {'całkowanie prądu', 'EKF', 'EKF-AR'};
figure('Position', [80 120 1100 420]); hold on; grid on
for j = 1:3, plot(L.t/60, 100*(L.soc_hat(:, j) - L.soc), 'DisplayName', nm{j}); end
xlabel('Czas [min]'); ylabel('Błąd SOC [p.p.]'); ylim([-16 16]); legend('Location', 'best');
w = L.t > 600;
for j = 1:3, fprintf('%-17s RMSE po 10 min: %.2f p.p.\n', nm{j}, 100*rms(L.soc_hat(w, j) - L.soc(w))); end

%% 2. Co jeszcze wie filtr: przesunięcie czujnika i rezystancja
fprintf('Przesunięcie czujnika: %.2f A (prawda %.2f A)\n', L.b(end), o.sensor.off_I);
fprintf('Mnożnik rezystancji: %.3f (prawda %.3f)\n', L.r(end), o.r_scale);

%% 3. Strojenie: niepewność początkowa rezystancji
for s0 = [0.02 0.2 1]                      % ZMIEŃ: odchylenie początkowe mnożnika r
    Pk = P; Pk.ekf.s0_r = s0; Lk = simulate_estimation(Pk, o);
    k = find(abs(Lk.r - o.r_scale) > 0.05, 1, 'last');
    fprintf('s0_r = %.2f: błąd rezystancji poniżej 0,05 po %.1f min\n', s0, Lk.t(k)/60);
end

%% 4. Jaki błąd R_an wytrzymuje zapas 15 mV
soc = 0.2:0.2:0.8;
for s = soc
    U = anode_ocp(P, s);
    fprintf('SOC %.0f%%: dopuszczalny błąd R_an %.0f%%\n', 100*s, 100*P.phi_margin/(U - P.phi_margin));
end

%% 5. Limit nominalny, odporny i adaptacyjny
c = 1.3;                                   % ZMIEŃ: rzeczywista rezystancja względem modelu
Pt = P; Pt.R0_ref = c*P.R0_ref; Pt.R1_ref = c*P.R1_ref; Pt.R_an_ref = c*P.R_an_ref;
q = struct('Ta', -5, 'soc_plug', 0.2, 'drive_s', 0, 'sensor', struct('off_I', 1));
for s = {'LIFE', 'LIFE_ROB', 'LIFE_ADR'}
    r = simulate_session(Pt, strategy_config(P, s{1}), q, P);
    fprintf('%-9s czas %.1f min, potencjał anody min %6.1f mV, litowanie %.0f ppm\n', S.short(s{1}), r.t_charge_min, r.phi_min_mV, r.Q_pl_ppm);
end

%% 6. MPC i LIFE na mrozie
q = struct('Ta', -10, 'soc_plug', 0.2, 'drive_s', 0);
figure('Position', [80 120 1100 420]); tiledlayout(1, 2);
a1 = nexttile; hold on; a2 = nexttile; hold on
for s = {'LIFE', 'MPC'}
    [r, M] = simulate_session(P, strategy_config(P, s{1}), q);
    plot(a1, M.t/60, M.Tc, 'Color', S.col(s{1}), 'DisplayName', s{1}); plot(a2, M.t/60, M.u, 'Color', S.col(s{1}), 'DisplayName', s{1});
    fprintf('%-5s czas %.1f min, energia %.2f kWh, utrata %.0f ppm\n', s{1}, r.t_charge_min, r.E_TM_kWh, r.dQ_ppm);
end
xlabel(a1, 'Czas [min]'); ylabel(a1, 'T_c [°C]'); legend(a1, 'Location', 'southeast'); xlabel(a2, 'Czas [min]'); ylabel(a2, 'Sterowanie termiczne u');

%% 7. Horyzont i waga energii
for n = [5 30]                             % ZMIEŃ: horyzont w krokach po 30 s
    for w = [0.1 1]                        % ZMIEŃ: waga energii [min/kWh]
        Pk = P; Pk.mpc.N = n; Pk.mpc.w_E = w; r = simulate_session(Pk, strategy_config(Pk, 'MPC'), q);
        fprintf('horyzont %4.1f min, waga %.1f: czas %.1f min, energia %.2f kWh\n', n*Pk.mpc.Ts/60, w, r.t_charge_min, r.E_TM_kWh);
    end
end

%% Zadania
% 1. Ustaw off_V = 0,005 w strukturze sensor. Przy jakim SOC błąd jest największy i jak wynika to z nachylenia OCV?
% 2. Dobierz phi_margin tak, aby limit nominalny był bezpieczny przy c = 1,3. Ile wydłuży się ładowanie?
% 3. Znajdź najkrótszy horyzont, przy którym MPC zaczyna grzać baterię w −20°C.
