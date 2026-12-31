function T = run_ekf_blocks()
%RUN_EKF_BLOCKS  E26. Filtr Kalmana z bloczków Simulinka i skrypt MATLAB.
%
%   Model btms_estymator.slx liczy ogniwo, czujniki i filtr EKF-AR blokami
%   standardowymi. Funkcja porównuje go ze skryptem simulate_estimation
%   w czterech przypadkach i zapisuje schematy podsystemów.
S = plot_style();
fprintf('\n=== E26: estymator SOC w Simulinku ze standardowych bloków ===\n');
here = fileparts(mfilename('fullpath')); model = 'btms_estymator';
if ~exist(fullfile(here, [model '.slx']), 'file'), build_ekf_blocks(model); end
load_system(fullfile(here, [model '.slx']));
figdir = fullfile(fileparts(here), 'figures');
Q = [1.25 2 -0.15 20; 0.85 -1.5 0.10 0; 1.10 0.5 -0.05 35; 1.30 -2 0.15 -10];   % r, b [A], błąd SOC, Ta
n = size(Q, 1); rows = zeros(n, 10); R = cell(n, 2);
for c = 1:n
    [~, L] = ekf_blocks_params(Q(c, 1), Q(c, 2), Q(c, 3), Q(c, 4));
    so = sim(model); m = numel(L.t);
    f = @(v) reshape(so.(v), [], 1); g = @(v) subsref(f(v), substruct('()', {1:m}));
    B = struct('soc', g('log_SOC'), 'hat', g('log_SOC_hat'), 'b', g('log_b_hat'), 'r', g('log_r_hat'));
    w = L.t > 600;
    rows(c, :) = [Q(c, :) .* [1 1 100 1], 100*rms(B.hat(w) - B.soc(w)), 100*rms(L.soc_hat(w, 3) - L.soc(w)), ...
        100*max(abs(B.hat - L.soc_hat(:, 3))), max(abs(B.b - L.b)), max(abs(B.r - L.r)), B.r(end)];
    R(c, :) = {B, L};
end
T = array2table(rows, 'VariableNames', {'r_true', 'offset_true_A', 'soc_error_start_pp', 'Ta_C', 'rmse_blocks_pp', 'rmse_matlab_pp', ...
    'max_dSOC_pp', 'max_doffset_A', 'max_dr', 'r_hat_end'});
save_csv(T, 'e26_simulink_blocks'); disp(T);
ekf_blocks_params(); sim(model);      % przypadek domyślny, aby bloki Display na schemacie pokazywały jego wynik
sub = {'', 'e26_simulink_bloki'; '/Filtr Kalmana EKF-AR', 'e26_simulink_filtr'; '/Filtr Kalmana EKF-AR/Wzmocnienie', 'e26_simulink_wzmocnienie'; ...
    '/Filtr Kalmana EKF-AR/Predykcja', 'e26_simulink_predykcja'};
for k = 1:size(sub, 1)
    try
        print(['-s' model sub{k, 1}], '-dpng', '-r180', fullfile(figdir, [sub{k, 2} '.png']));
        fprintf('   wykres: figures/%s.png\n', sub{k, 2});
    catch err
        fprintf('   schematu nie zapisano: %s\n', err.message);
    end
end
close_system(model, 0);

fig = figure('Position', [60 60 1450 430]);
tiledlayout(1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');
cl = {S.blue, S.orange, S.green, S.purple};
q = {@(x) 100*(x.hat - x.soc), @(x) 100*(x.soc_hat(:, 3) - x.soc), 'Błąd SOC [p.p.]', 'Estymata SOC', [-4 4]
     @(x) x.b, @(x) x.b, 'Przesunięcie czujnika [A]', 'Estymata przesunięcia czujnika prądu', [-3 3]
     @(x) x.r, @(x) x.r, 'Mnożnik rezystancji', 'Estymata rezystancji', [0.7 1.5]};
for k = 1:3
    nexttile; hold on
    for c = 1:n
        t = R{c, 2}.t/60;
        plot(t, q{k, 1}(R{c, 1}), 'Color', cl{c}, 'LineWidth', 3, 'DisplayName', sprintf('%d°C, r = %s', Q(c, 4), num_pl(Q(c, 1), 2)));
        plot(t, q{k, 2}(R{c, 2}), 'k--', 'LineWidth', 0.9, 'HandleVisibility', 'off');
    end
    plot(nan, nan, 'k--', 'LineWidth', 0.9, 'DisplayName', 'skrypt MATLAB');
    ylim(q{k, 5}); xlim([0 75]); xlabel('Czas [min]'); ylabel(q{k, 3}); title(q{k, 4});
    if k == 1, legend('Location', 'northeast'); end
end
save_fig(fig, 'e26_simulink_zgodnosc');
end
