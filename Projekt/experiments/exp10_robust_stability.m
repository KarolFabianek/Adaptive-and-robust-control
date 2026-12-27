function [T, G] = exp10_robust_stability()
%EXP10_ROBUST_STABILITY  E10. Stabilność odporna pętli chłodzenia.
%
%   Układ zamknięty x = [Tc; Ts; Tc_hat; z] ma macierz A(rho, u0, delta).
%   1. Wspólna macierz P > 0 spełniająca A'P + PA < 0 w każdym punkcie siatki
%      oznacza stabilność przy dowolnie szybkich zmianach rho i u0.
%   2. Zapas stabilności Ms = max|S| i zapas opóźnienia dla niepewnych parametrów.
P = bms_params();
S = plot_style();
fprintf('\n=== E10: stabilność odporna ===\n');

%% Wspólna funkcja Lapunowa
rhos = [4:0.5:13.5, 13.82, 14:20];
[g1, g2, g3, g4] = ndgrid([-0.2 0.2], [-0.2 0.2], [-0.1 0.1], [-0.5 0.5]);
dv = [zeros(1, 4); g1(:), g2(:), g3(:), g4(:)];
Pm = cell(1, 2); rate = zeros(1, 2); nA = numel(rhos)*2*size(dv, 1);
for g = 0:1
    Ag = zeros(4, 4, nA); k = 0;
    for r = rhos
        for u0 = [0 1]
            for j = 1:size(dv, 1)
                k = k + 1; Ag(:,:,k) = closed_loop(P, r, u0, g, dv(j, :));
            end
        end
    end
    [Pm{g+1}, rate(g+1)] = common_lyapunov(Ag);
    fprintf('   %s: wspólna P dla %d macierzy, gwarantowany zanik %.2e 1/s\n', tern(g, 'GS', 'PI'), nA, rate(g+1));
end

%% Zapas stabilności dla parametrów losowych
rr = 4:1:20; N = 200; w = logspace(-5, -1, 600);
rs = RandStream('mt19937ar', 'Seed', 10);
D = (2*rand(rs, N, 4) - 1).*[0.2 0.2 0.1 0.5];
Ms = zeros(numel(rr), 2, 3); dm = Ms; wc = Ms;
for i = 1:numel(rr)
    for g = 0:1
        v = zeros(N + 1, 3);
        for j = 0:N
            dj = zeros(1, 4); if j, dj = D(j, :); end
            L = loop_tf(P, rr(i), 0.3, g, dj, w);
            k = find(abs(L(1:end-1)) >= 1 & abs(L(2:end)) < 1, 1);
            ph = unwrap(angle(L));
            a = log(abs(L(k)))/log(abs(L(k))/abs(L(k+1)));
            wk = w(k)*(w(k+1)/w(k))^a;
            v(j+1, :) = [max(1./abs(1 + L)), (pi + ph(k) + a*(ph(k+1) - ph(k)))/wk, wk];
        end
        Ms(i, g+1, :) = [v(1,1), min(v(:,1)), max(v(:,1))];
        dm(i, g+1, :) = [v(1,2), min(v(:,2)), max(v(:,2))];
        wc(i, g+1, :) = [v(1,3), min(v(:,3)), max(v(:,3))];
    end
end
T = table(rr', Ms(:,1,1), Ms(:,1,3), dm(:,1,1)/60, dm(:,1,2)/60, 1e3*wc(:,1,1), ...
    Ms(:,2,1), Ms(:,2,3), dm(:,2,1)/60, dm(:,2,2)/60, 1e3*wc(:,2,1), 'VariableNames', ...
    {'rho_K','PI_Ms','PI_Ms_worst','PI_delay_min','PI_delay_worst_min','PI_wc_mrad_s', ...
     'GS_Ms','GS_Ms_worst','GS_delay_min','GS_delay_worst_min','GS_wc_mrad_s'});
save_csv(T, 'e10_robust_margins');
G = table({'PI'; 'GS'}, rate', [nA; nA], ...
    double(rate' >= 0), 'VariableNames', {'controller','guaranteed_decay_1_s','grid_matrices','common_P_found'});
save_csv(G, 'e10_common_lyapunov');
disp(G); disp(T);

%% Wykresy
fig = figure('Position', [60 60 1350 430]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; hold on
th = linspace(0, 2*pi, 200); m = 1/max(Ms(:, 2, 3));
fill(-1 + m*cos(th), m*sin(th), S.grey, 'FaceAlpha', 0.25, 'EdgeColor', 'none', 'DisplayName', 'obszar omijany przez GS');
% 10 K i 13 K się pokrywają: 10 K szeroko pod spodem, 13 K przerywaną na wierzchu
for q = {10, S.blue, '-', 5, ' (= 13 K)'; 5, S.orange, '-', 2, ''; 13, S.green, '--', 2, ''}'
    L = loop_tf(P, q{1}, 0.3, 1, zeros(1, 4), w);
    plot(real(L), imag(L), q{3}, 'Color', q{2}, 'LineWidth', q{4}, ...
        'DisplayName', sprintf('GS, \\rho = %d K%s', q{1}, q{5}));
end
plot(-1, 0, 'k+', 'MarkerSize', 11, 'LineWidth', 2, 'HandleVisibility', 'off');
axis equal; xlim([-2 1]); ylim([-2.2 1.05]); xlabel('Re L'); ylabel('Im L');
title('Wykres Nyquista'); legend('Location', 'southwest');
nexttile; hold on
cl = {S.purple, S.green}; nz = {'PI', 'GS'};
for g = 1:2
    fill([rr, fliplr(rr)]', [squeeze(dm(:,g,2)); flipud(squeeze(dm(:,g,3)))]/60, cl{g}, ...
        'FaceAlpha', 0.2, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    plot(rr, dm(:,g,1)/60, 'Color', cl{g}, 'DisplayName', nz{g});
end
fill(nan(1, 3), nan(1, 3), S.grey, 'FaceAlpha', 0.25, 'EdgeColor', 'none', ...
    'DisplayName', sprintf('pasmo: %d losowych parametrów', N));
xlim([4 20]); xlabel('\rho = T_s - T_{chill} [K]'); ylabel('Zapas opóźnienia [min]'); ylim([0 inf]);
title('Dopuszczalne opóźnienie w pętli'); legend('Location', 'northeast');
nexttile; hold on
[t, V] = switching(P, Pm{2});
semilogy(t/3600, V, 'Color', S.green);
bound = exp(-2*rate(2)*t);
semilogy(t/3600, bound, 'k--');
set(gca, 'YScale', 'log'); ylim([1e-5 2]);
xlabel('Czas [h]'); ylabel('V(x)/V(x_0)');
title('Funkcja Lapunowa przy losowych skokach \rho');
h = findobj(gca, 'Type', 'line');
legend([h(end), h(1)], {'20 losowych przebiegów', 'gwarantowana granica'}, 'Location', 'northeast');
save_fig(fig, 'e10_robust_stability');
end

function A = closed_loop(P, rho, u0, g, d)
[Kp, Ki] = gs_gains(P, P.T_chill + rho, g);
[a, b] = plant_matrices(P, rho, u0, d);
A = [a(:, 1:2), a(:, 3) + b*Kp, b; 0 0 Ki 0];
end

function [a, b, c] = plant_matrices(P, rho, u0, d)
% d: względne odchyłki Gcs, Gcool, pojemności cieplnych i Gamb
Gcs = P.Gcs*(1 + d(1)); Gco = P.Gcool*(1 + d(2));
Cc = P.Cc*(1 + d(3)); Cs = P.Cs*(1 + d(3)); Ga = P.Gamb*(1 + d(4));
if P.Gcool*rho < P.Qcool_max
    gain = Gco*rho; damp = Gco*u0;
else
    gain = P.Qcool_max*(1 + d(2)); damp = 0;
end
a = [-Gcs/Cc, Gcs/Cc, 0; Gcs/Cs, -(Gcs + Ga + damp)/Cs, 0; 0, P.Gcs/P.Cc, -P.Gcs/P.Cc];
b = [0; -gain/Cs; 0];
c = [0 0 1];
end

function L = loop_tf(P, rho, u0, g, d, w)
[Kp, Ki] = gs_gains(P, P.T_chill + rho, g);
[a, b, c] = plant_matrices(P, rho, u0, d);
L = zeros(size(w));
for k = 1:numel(w)
    s = 1i*w(k);
    L(k) = -(Kp + Ki/s)*(c*((s*eye(3) - a)\b));
end
end

function [Pb, rate] = common_lyapunov(Ag)
% Największe alfa, dla którego istnieje P > 0: A'P + PA + 2 alfa P < 0 (bisekcja)
lo = -1; hi = 1e-3; Pb = [];
[P0, ok] = lmi_ellipsoid(Ag, 0);
if ok, lo = 0; Pb = P0; end
for k = 1:12
    if lo < 0, break, end
    al = (lo + hi)/2;
    [P0, ok] = lmi_ellipsoid(Ag, al);
    if ok, lo = al; Pb = P0; else, hi = al; end
end
rate = lo;
end

function [Pb, ok] = lmi_ellipsoid(Ag, al)
% Metoda elipsoidy: znajduje P albo wykazuje, że układ nierówności jest sprzeczny
Am = mean(Ag, 3); I = eye(4);
P0 = reshape(-(kron(I, Am') + kron(Am', I))\reshape(diag([1 1 1 3e3]), [], 1), 4, 4);
R = chol((P0 + P0')/2);
B = pagemtimes(pagemtimes(R, Ag), inv(R));
[jj, ii] = find(tril(ones(4))); n = 10;
E = zeros(4, 4, n);
for k = 1:n, E(ii(k), jj(k), k) = 1; E(jj(k), ii(k), k) = 1; end
x = double(ii == jj); H = 400*eye(n); Pb = []; ok = false;
for it = 1:5000
    X = sum(E.*reshape(x, 1, 1, n), 3);
    [v, e] = eig(X, 'vector');
    if e(1) < 1e-3
        y = v(:, 1); c = -quad_form(E, y, y); val = 1e-3 - e(1);
    elseif e(4) > 1e3
        y = v(:, 4); c = quad_form(E, y, y); val = e(4) - 1e3;
    else
        F = pagemtimes(X, B); F = F + pagetranspose(F) + 2*al*X;
        ev = squeeze(max(pageeig(F), [], 1)); [val, m] = max(ev);
        if val < 0, Pb = R'*X*R; ok = true; return, end
        [v, ~] = eig((F(:,:,m) + F(:,:,m)')/2, 'vector'); y = v(:, end);
        c = 2*quad_form(E, y, B(:,:,m)*y) + 2*al*quad_form(E, y, y);
    end
    q = sqrt(c'*H*c); a = val/q;
    if a >= 1, return, end
    b = H*c/q;
    x = x - (1 + n*a)/(n + 1)*b;
    H = n^2/(n^2 - 1)*(1 - a^2)*(H - 2*(1 + n*a)/((n + 1)*(1 + a))*(b*b'));
end
end

function c = quad_form(E, y, z)
c = squeeze(pagemtimes(pagemtimes(y', E), z));
end

function [t, V] = switching(P, Pm)
% Układ nominalny z losowym punktem pracy zmienianym co 60 s
rs = RandStream('mt19937ar', 'Seed', 3);
dt = 10; t = (0:dt:6*3600)'; n = numel(t);
V = zeros(n, 20);
for q = 1:20
    x = randn(rs, 4, 1).*[2; 2; 2; 0.02];
    V(1, q) = x'*Pm*x;
    for k = 2:n
        if mod(k - 2, 6) == 0
            Ad = expm(closed_loop(P, 4 + 16*rand(rs), rand(rs), 1, zeros(1, 4))*dt);
        end
        x = Ad*x;
        V(k, q) = x'*Pm*x;
    end
    V(:, q) = V(:, q)/V(1, q);
end
end
