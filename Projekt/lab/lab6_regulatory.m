%% LAB 6. Regulatory LQI, H-nieskończoność i MRAC
% Sterowanie adaptacyjne i odporne, BTMS. Karol Fabianek, Paweł Fortuna
%
% Cel: zaprojektować regulator optymalny, odporny i adaptacyjny dla tego
% samego pakietu, a potem porównać je w próbie z awarią chłodzenia.
% Uruchamiaj sekcje po kolei (Ctrl+Enter) i zmieniaj liczby oznaczone ZMIEŃ.

%% 1. Model liniowy pakietu
if ~exist('bms_setup', 'file'), cd('..'); end
bms_setup;
P = bms_params(); S = plot_style();
D = design_regulators(P);
% Stan: [Tc - Tref; Ts - Tref; całka uchybu], wejście: chłodzenie u
disp('A ='); disp(D.A); disp('B ='); disp(D.B);
fprintf('Rząd macierzy sterowalności: %d\n', rank([D.B/norm(D.B), D.A*D.B/norm(D.A*D.B), D.A^2*D.B/norm(D.A^2*D.B)]));

%% 2. LQI: iteracja równania Riccatiego
[K, X, n] = riccati_dare(D.lqi.Ad, D.lqi.Bd, D.lqi.Q, D.lqi.R);
fprintf('LQI: K = [%.3f %.3f %.5f], %d iteracji\n', K, n);
fprintf('Bieguny pętli dyskretnej: %s\n', mat2str(abs(eig(D.lqi.Ad - D.lqi.Bd*K))', 5));

%% 3. Waga sterowania: dokładność kosztem ruchu elementu wykonawczego
sc = bench_scenario(); U = [1 1 1 1 1 15 0.05];
for u_max = [0.05 0.25 1]                 % ZMIEŃ: dopuszczalne odchylenie sterowania
    Dk = design_regulators(P, struct('u_max', u_max));
    M = bench_metrics(simulate_bench(P, Dk, 'LQI', sc, U), sc);
    fprintf('u_max = %.2f: największy uchyb %.2f K, zmienność sterowania %.0f na godzinę\n', u_max, M.peak_load, M.activity);
end

%% 4. H-nieskończoność: dla jakiej niepewności istnieje gwarancja
for r = [0.4 0.67 0.9]                    % ZMIEŃ: niepewność wzmocnienia chłodzenia
    Dk = design_regulators(P, struct('r_gain', r));
    if Dk.hinf.gamma_min <= 1, s = 'gwarancja stabilności'; else, s = 'brak gwarancji'; end
    fprintf('Niepewność +-%.0f%%: gamma_min = %.3f, %s\n', 100*r, Dk.hinf.gamma_min, s);
end

%% 5. MRAC: szybkość adaptacji
figure('Position', [80 120 1100 420]); hold on; grid on
for g = [0.2 1 8]                         % ZMIEŃ: mnożnik szybkości adaptacji
    Dk = design_regulators(P, struct('gam', 0.025*g));
    L = simulate_bench(P, Dk, 'MRAC', sc, U);
    plot(sc.t/60, 100*L.eta, 'DisplayName', sprintf('szybkość x %g', g));
end
stairs(sc.t/60, 100*sc.theta, 'k--', 'DisplayName', 'wartość rzeczywista');
xlabel('Czas [min]'); ylabel('Estymata sprawności chłodzenia [%]'); ylim([30 180]); legend('Location', 'northeast');
title('Zbyt szybka adaptacja drga, zbyt wolna nie nadąża');

%% 6. Porównanie w tej samej próbie
figure('Position', [80 120 1100 420]); hold on; grid on
for c = 1:7
    L = simulate_bench(P, D, S.reg.keys{c}, sc, U); M = bench_metrics(L, sc);
    plot(sc.t/60, L.Tc, 'Color', S.reg.col{c}, 'DisplayName', S.reg.short{c});
    fprintf('%-6s uchyb po skoku strat %.2f K, po awarii %.2f K\n', S.reg.short{c}, M.peak_load, M.peak_fault);
end
xlabel('Czas [min]'); ylabel('T_c [°C]'); legend('Location', 'eastoutside'); title('Próba stanowiskowa');

%% Pytania
% 1. Dlaczego SMC po awarii ma stały uchyb, a LQI wraca do wartości zadanej?
% 2. Który regulator ma najmniejszy zapas opóźnienia? Sprawdź results/e24_margins.csv.
% 3. Co się stanie, gdy sprawność chłodzenia spadnie do 20%? Użyj bench_scenario(0.2).
