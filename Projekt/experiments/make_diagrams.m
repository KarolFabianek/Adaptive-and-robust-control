function make_diagrams()
%MAKE_DIAGRAMS  Rysunki: układ sterowania, model pakietu i pętla szybkiego ładowania.
S = plot_style();
P = bms_params();
schemat_ukladu(S);
schemat_modelu(S, P);
schemat_sesji(S);
end

%% Struktura układu sterowania
function schemat_ukladu(S)
fig = figure('Position', [40 40 1500 860]);
ax = axes('Position', [0 0 1 1]); hold(ax, 'on'); axis(ax, 'off');
xlim([0 150]); ylim([0 90]);
text(75, 86.5, 'Układ sterowania baterią w trzech skalach czasu', 'FontSize', 20, 'FontWeight', 'bold', ...
    'Color', S.navy, 'HorizontalAlignment', 'center');
pasmo_czasu(2, 62, 'raz w miesiącu', S.purple);
pasmo_czasu(2, 36, 'sesja i doba', S.blue);
pasmo_czasu(2, 6, 'co 1 s', S.green);

blok(24, 64, 28, 13, {'Estymator RLS', 'poziom i trend SOH'}, S.purple);
blok(62, 64, 26, 13, {'Regulator PI', 'e = SOH_{ref} - SOH_{est}'}, S.purple);
blok(98, 64, 30, 13, {'Poziom ochrony \lambda', 'od 0 (komfort) do 1 (ochrona)'}, S.purple);

blok(24, 38, 32, 14, {'Planowanie ładowania', 'docelowy SOC 85 ... 65%', 'ładowanie przed wyjazdem'}, S.blue);
blok(66, 38, 28, 14, {'Podgrzewanie', 'do 22°C przed', 'szybkim ładowaniem'}, S.blue);
blok(104, 38, 30, 14, {'Progi chłodzenia', 'jazda, postój z ładowarką,', 'postój bez ładowarki'}, S.blue);

blok(24, 8, 26, 16, {'Limit prądu', 'min(ładowarka, profil,', 'temperatura, anoda, CV)'}, S.green);
blok(58, 8, 26, 16, {'Regulator GS-PI', 'k = 17 K/(T_s - T_{chill})', 'anti-windup, FF od I^2R'}, S.green);
blok(92, 14.5, 22, 10, {'Obserwator', 'T_c z pomiaru T_s'}, S.green);
blok(122, 7, 26, 18.5, {'Pakiet 96s50p', '60,5 kWh', 'chiller 6,5 kW', 'grzałka 5 kW'}, S.navy);

strzalka([52 64+6.5], [62 64+6.5], '');
strzalka([88 64+6.5], [98 64+6.5], '');
strzalka([113 64], [113 52], '\lambda');
strzalka([113 64], [81 52], '');
strzalka([113 64], [40 52], '');
strzalka([40 38], [37 24], 'docelowy SOC');
strzalka([81 38], [65 24], 'T_{ref}');
strzalka([119 38], [77 24], '');
strzalka([50 16], [58 16], '');
linia([37 8], [37 1.5]); linia([37 1.5], [135 1.5]); strzalka([135 1.5], [135 7], '');
text(86, 3.2, 'prąd ładowania I', 'FontSize', 10, 'Color', kolor_tekstu, 'HorizontalAlignment', 'center');
strzalka([84 17], [92 17], '');
text(88, 15.6, 'Q_{gen}', 'FontSize', 9, 'Color', kolor_tekstu, 'HorizontalAlignment', 'center');
strzalka([84 11], [122 11], '');
text(103, 12.4, 'chłodzenie i grzanie u', 'FontSize', 10, 'Color', kolor_tekstu, 'HorizontalAlignment', 'center');
strzalka([122 22], [114 22], 'T_s');
strzalka([92 21.5], [84 21.5], '');
text(88, 23, 'T_c', 'FontSize', 10, 'Color', kolor_tekstu, 'HorizontalAlignment', 'center');
linia([148 25.5], [148 79.3]); linia([148 79.3], [38 79.3]); strzalka([38 79.3], [38 77], '');
text(93, 80.6, 'pomiar pojemności raz w miesiącu', 'FontSize', 10, 'Color', kolor_tekstu, 'HorizontalAlignment', 'center');
save_fig(fig, 'schemat_ukladu');
end

%% Model pakietu: obwód zastępczy i sieć cieplna
function schemat_modelu(S, P)
fig = figure('Position', [40 40 1500 640]);
ax = axes('Position', [0 0 1 1]); hold(ax, 'on'); axis(ax, 'off');
xlim([0 154]); ylim([0 67]);
text(75, 63.5, 'Model obiektu: obwód zastępczy ogniwa i model cieplny pakietu', 'FontSize', 18, ...
    'FontWeight', 'bold', 'Color', S.navy, 'HorizontalAlignment', 'center');
text(34, 56.5, 'Ogniwo, model 1RC', 'FontSize', 14, 'FontWeight', 'bold', 'Color', S.blue, 'HorizontalAlignment', 'center');
przewod([6 10], [41 41]); zrodlo_napiecia(14, 41, 'OCV(SOC)');
przewod([18 24], [41 41]); rezystor(24, 41, 'R_0'); przewod([32 38], [41 41]);
przewod([38 38], [35 47]); przewod([38 42], [47 47]); przewod([38 42], [35 35]);
rezystor(42, 47, 'R_1'); kondensator(46, 35, 'C_1'); przewod([50 54], [47 47]); przewod([50 54], [35 35]);
przewod([54 54], [35 47]); przewod([54 62], [41 41]);
plot(6, 41, 'o', 'MarkerFaceColor', S.navy, 'Color', S.navy); plot(62, 41, 'o', 'MarkerFaceColor', S.navy, 'Color', S.navy);
text(34, 24, sprintf('U = OCV(SOC) + U_1 + R_0 I,   \\tau = R_1C_1 = %d s', P.tau1), 'FontSize', 12, 'HorizontalAlignment', 'center');
text(34, 19, sprintf('R_0 = %d m\\Omega,  R_1 = %d m\\Omega przy 25°C', 1000*P.R0_ref, 1000*P.R1_ref), 'FontSize', 12, 'HorizontalAlignment', 'center');
text(34, 14, 'anoda: \phi = U_{an}(SOC) - I R_{an}(T, SOH)', 'FontSize', 12, 'HorizontalAlignment', 'center');
text(34, 9, strrep(sprintf('pakiet %ds%dp: %d ogniw, %.0f Ah, %.1f kWh', P.ns, P.np, P.ns*P.np, P.Q_pack_Ah, P.E_pack_kWh), '.', ','), ...
    'FontSize', 12, 'HorizontalAlignment', 'center', 'Color', S.grey);

text(112, 56.5, 'Model cieplny dwuwęzłowy', 'FontSize', 14, 'FontWeight', 'bold', 'Color', S.orange, 'HorizontalAlignment', 'center');
wezel_cieplny(88, 43, 'T_c', 'rdzeń', S.red, -1); wezel_cieplny(118, 43, 'T_s', 'powierzchnia', S.orange, 1);
przewod([92 100], [43 43]); rezystor(100, 43, ''); przewod([108 114], [43 43]);
text(104, 47.5, sprintf('G_{cs} = %d W/K', P.Gcs), 'FontSize', 11, 'HorizontalAlignment', 'center');
strzalka([88 55], [88 47], 'I^2R_0 + U_1^2/R_1');
przewod([122 126], [43 43]); rezystor(126, 43, ''); przewod([134 138], [43 43]);
text(139.5, 43, 'T_a', 'FontSize', 13, 'FontWeight', 'bold');
text(130, 47.5, sprintf('G_{amb} = %d W/K', P.Gamb), 'FontSize', 11, 'HorizontalAlignment', 'center');
strzalka([118 39], [118 31], '');
blok(102, 23, 32, 8, {strrep(sprintf('chiller %.1f kW, T_{chill} = %d°C', P.Qcool_max/1000, P.T_chill), '.', ',')}, S.blue);
text(112, 16, 'C_c dT_c/dt = Q_{gen} - G_{cs}(T_c - T_s)', 'FontSize', 12, 'HorizontalAlignment', 'center');
text(112, 11, 'C_s dT_s/dt = G_{cs}(T_c - T_s) - G_{amb}(T_s - T_a) - Q_{chl}', 'FontSize', 12, 'HorizontalAlignment', 'center');
text(112, 6, sprintf('C_c = %.0f kJ/K,  C_s = %.0f kJ/K', P.Cc/1000, P.Cs/1000), 'FontSize', 11, 'HorizontalAlignment', 'center', 'Color', S.grey);
save_fig(fig, 'schemat_modelu');
end

%% Pętla szybkiego ładowania z estymatorem, limitem anody i MPC
function schemat_sesji(S)
fig = figure('Position', [40 40 1500 700]);
ax = axes('Position', [0 0 1 1]); hold(ax, 'on'); axis(ax, 'off');
xlim([0 150]); ylim([0 70]);
text(75, 66, 'Szybkie ładowanie: estymacja stanu, limit anody i sterowanie predykcyjne', 'FontSize', 19, 'FontWeight', 'bold', ...
    'Color', S.navy, 'HorizontalAlignment', 'center');
blok(116, 34, 30, 18, {'Pakiet 96s50p', 'rezystancja nieznana', '0,8 ... 1,3 modelu'}, S.navy);
blok(116, 8, 30, 14, {'Czujniki', 'I: przesunięcie, wzmocnienie', 'U: szum, próbki odstające'}, S.grey);
blok(66, 5, 36, 20, {'Filtr Kalmana EKF-AR', 'SOC, V_1, b, r', 'adaptacja wariancji pomiaru', 'waga Hubera'}, S.blue);
blok(66, 34, 36, 18, {'Limit prądu anody', 'I_{an} = n_p (U_{an} - 15 mV) / R', 'R = (r + 2\sigma_r) (1 + \delta) R_{an}'}, S.green);
blok(14, 34, 36, 18, {'MPC, co 30 s', 'horyzont 15 min', 'czas, energia, utrata pojemności'}, S.red);
blok(14, 8, 36, 14, {'Obserwator temperatury', 'T_c z pomiaru T_s'}, S.green);
strzalka([131 34], [131 22], 'I, U, T_s');
strzalka([116 15], [102 15], 'I_m, U_m');
strzalka([84 25], [84 34], 'SOC, r, \sigma_r');
strzalka([102 43], [116 43], 'I');
strzalka([50 43], [66 43], 'I_{MPC}');
strzalka([50 15], [66 15], 'T_c');
strzalka([32 22], [32 34], 'T_c');
linia([74 25], [74 29]); linia([74 29], [44 29]); strzalka([44 29], [44 34], '');
text(59, 30.4, 'estymata stanu', 'FontSize', 10, 'Color', kolor_tekstu, 'HorizontalAlignment', 'center');
linia([32 52], [32 58]); linia([32 58], [131 58]); strzalka([131 58], [131 52], '');
text(82, 59.6, 'chłodzenie i grzanie u', 'FontSize', 10, 'Color', kolor_tekstu, 'HorizontalAlignment', 'center');
linia([140 8], [140 2.5]); linia([140 2.5], [32 2.5]); strzalka([32 2.5], [32 8], '');
text(116, 3.8, 'T_s, I', 'FontSize', 10, 'Color', kolor_tekstu, 'HorizontalAlignment', 'center');
save_fig(fig, 'schemat_sesji');
end

%% Elementy rysunku
function c = kolor_linii()
c = [0.3 0.33 0.4];
end

function c = kolor_tekstu()
c = [0.2 0.2 0.25];
end

function pasmo_czasu(x, y, txt, c)
fill([x 150 150 x], [y y y+20 y+20], c, 'FaceAlpha', 0.05, 'EdgeColor', 'none');
text(x + 1, y + 18.5, txt, 'FontSize', 12, 'FontWeight', 'bold', 'Color', c);
end

function blok(x, y, w, h, linie, c)
rectangle('Position', [x y w h], 'Curvature', 0.15, 'FaceColor', [1 1 1], 'EdgeColor', c, 'LineWidth', 2);
n = numel(linie);
for k = 1:n
    yy = y + h/2 + (n/2 - k + 0.5)*3.2;
    if k == 1, fw = 'bold'; fs = 12; kolor = c; else, fw = 'normal'; fs = 10.5; kolor = kolor_tekstu; end
    text(x + w/2, yy, linie{k}, 'HorizontalAlignment', 'center', 'FontSize', fs, 'FontWeight', fw, 'Color', kolor);
end
end

function linia(a, b)
plot([a(1) b(1)], [a(2) b(2)], 'Color', kolor_linii, 'LineWidth', 1.4, 'HandleVisibility', 'off');
end

% Strzałka z grotem w punkcie b i opcjonalnym opisem
function strzalka(a, b, txt)
linia(a, b);
d = b - a; d = d/norm(d); n = [-d(2) d(1)];
p = [b; b - 1.6*d + 0.7*n; b - 1.6*d - 0.7*n];
fill(p(:, 1), p(:, 2), kolor_linii, 'EdgeColor', 'none', 'HandleVisibility', 'off');
if ~isempty(txt)
    m = (a + b)/2;
    text(m(1) + 0.8, m(2) + 1.2, txt, 'FontSize', 10, 'Color', kolor_tekstu, 'BackgroundColor', 'w', 'Margin', 1);
end
end

function przewod(x, y)
plot(x, y, 'k', 'LineWidth', 1.6, 'HandleVisibility', 'off');
end

function rezystor(x, y, txt)
rectangle('Position', [x y-1.2 8 2.4], 'EdgeColor', 'k', 'LineWidth', 1.6, 'FaceColor', 'w');
text(x + 4, y + 3, txt, 'FontSize', 12, 'HorizontalAlignment', 'center');
end

function kondensator(x, y, txt)
przewod([x-4 x-0.6], [y y]); przewod([x+0.6 x+4], [y y]);
przewod([x-0.6 x-0.6], [y-2 y+2]); przewod([x+0.6 x+0.6], [y-2 y+2]);
text(x, y - 4, txt, 'FontSize', 12, 'HorizontalAlignment', 'center');
end

function zrodlo_napiecia(x, y, txt)
t = linspace(0, 2*pi, 60);
plot(x + 4*cos(t), y + 4*sin(t), 'k', 'LineWidth', 1.6, 'HandleVisibility', 'off');
text(x + 2, y, '+', 'FontSize', 13, 'HorizontalAlignment', 'center'); text(x - 2, y, '-', 'FontSize', 13, 'HorizontalAlignment', 'center');
text(x + 2, y + 7, txt, 'FontSize', 12, 'HorizontalAlignment', 'center');
end

function wezel_cieplny(x, y, txt, opis, c, g)
t = linspace(0, 2*pi, 60);
fill(x + 4*cos(t), y + 4*sin(t), c, 'FaceAlpha', 0.2, 'EdgeColor', c, 'LineWidth', 2);
text(x, y, txt, 'FontSize', 13, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
text(x, y + g*6.5, opis, 'FontSize', 11, 'HorizontalAlignment', 'center', 'Color', c);
end
