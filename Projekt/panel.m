function varargout = panel()
%PANEL  BTMS Studio: interaktywna aplikacja projektu.
%
%   Zakładki:
%     Projekt            wymagania, wynik główny, schemat układu, testy
%     Szybkie ładowanie  sesja DC z odtwarzaniem i cyfrowym bliźniakiem pakietu
%     Doba               24 h użytkowania w wybranym klimacie i miesiącu
%     10 lat             eksploatacja, pętla SOH, klimat z sinusoidy albo z norm
%     Regulator GS       pętla chłodzenia: moduł L(jw) i odpowiedź na zakłócenie
%     Metody sterowania  PI, GS, LQI, H∞, SMC i MRAC w próbie stanowiskowej
%     Estymacja          SOC z filtru Kalmana przy błędach czujników i rezystancji
%     Anoda              mapa bezpiecznego prądu ładowania
%     Simulink           uruchamianie czterech modeli z bloczków i porównanie ze skryptem
%     Wyniki             wykresy wszystkich eksperymentów
bms_setup();
P = bms_params();
S = plot_style();
root = fileparts(mfilename('fullpath'));
keys = {'CC','PI','GS','GS_SAFE','STD_100','STD_90','LIFE','LIFE_ADAPT','LIFE_PRO','LIFE_ROB','LIFE_ADR','MPC','MPC_ADR'};
long = keys(5:9);
clim = {'opole','madryt','dubaj'};
light = [0.95 0.97 0.99];

app.fig = uifigure('Name', 'BTMS Studio: ładowanie i temperatura baterii EV', 'Position', [40 40 1380 820], 'Color', 'w');
try theme(app.fig, 'light'); catch, end
g0 = uigridlayout(app.fig, [2 1], 'RowHeight', {58, '1x'}, 'Padding', 0, 'RowSpacing', 0);
header(g0);
tabs = uitabgroup(g0);
app.timer = [];
app.overview = tab_overview();
app.session = tab_session();
app.day = tab_day();
app.life = tab_life();
app.gs = tab_gs();
app.reg = tab_regulators();
app.est = tab_estimation();
app.anode = tab_anode();
app.simulink = tab_simulink();
app.gallery = tab_gallery();
app.fig.CloseRequestFcn = @close_app;
if nargout > 0, varargout = {app}; end

%% Nagłówek
    function header(p)
        h = uigridlayout(p, [2 2], 'ColumnWidth', {'1x', 420}, 'RowHeight', {28, 18}, ...
            'BackgroundColor', S.navy, 'Padding', [16 6 16 6], 'RowSpacing', 0);
        uilabel(h, 'Text', 'BTMS Studio', 'FontSize', 21, 'FontWeight', 'bold', 'FontColor', 'w');
        r = uilabel(h, 'Text', 'Politechnika Opolska, WEAiI', 'FontColor', [0.8 0.86 0.95], ...
            'HorizontalAlignment', 'right', 'FontSize', 13);
        r.Layout.Row = 1; r.Layout.Column = 2;
        s = uilabel(h, 'Text', 'Sterowanie ładowaniem i temperaturą pakietu 96s50p (60,5 kWh) z ograniczeniem starzenia', ...
            'FontColor', [0.8 0.86 0.95], 'FontSize', 12);
        s.Layout.Row = 2; s.Layout.Column = 1;
        a = uilabel(h, 'Text', 'Karol Fabianek, Paweł Fortuna', 'FontColor', [0.8 0.86 0.95], ...
            'HorizontalAlignment', 'right', 'FontSize', 12);
        a.Layout.Row = 2; a.Layout.Column = 2;
    end

%% Zakładka: Projekt
    function t = tab_overview()
        tb = uitab(tabs, 'Title', 'Projekt');
        gl = uigridlayout(tb, [2 2], 'ColumnWidth', {'1.05x', '1x'}, 'RowHeight', {'fit', '1x'}, ...
            'Padding', 14, 'RowSpacing', 12, 'ColumnSpacing', 16);
        rq = uipanel(gl, 'Title', 'Wymagania projektu i ich spełnienie (LIFE-PRO)', 'FontWeight', 'bold', 'BackgroundColor', 'w');
        rg = uigridlayout(rq, [4 2], 'ColumnWidth', {34, '1x'}, 'RowHeight', repmat({'fit'}, 1, 4), 'BackgroundColor', 'w');
        R = requirement_rows();
        for k = 1:4
            uilabel(rg, 'Text', R{k, 1}, 'FontSize', 22, 'FontColor', R{k, 3}, 'FontWeight', 'bold');
            uilabel(rg, 'Text', R{k, 2}, 'WordWrap', 'on', 'FontSize', 13, 'Interpreter', 'html');
        end
        sp = uipanel(gl, 'Title', 'SOH po 10 latach [%] (E05)', 'FontWeight', 'bold', 'BackgroundColor', 'w');
        sg = uigridlayout(sp, [2 1], 'RowHeight', {'1x', 'fit'}, 'BackgroundColor', 'w');
        t.soh = uitable(sg, 'FontSize', 13, 'RowName', {});
        uilabel(sg, 'Text', 'Czerwone pola nie spełniają wymagania 80%.', ...
            'FontColor', S.grey, 'WordWrap', 'on');
        fill_soh_table(t.soh);
        im = uiimage(gl, 'ScaleMethod', 'fit');
        f = fullfile(root, 'figures', 'schemat_ukladu.png');
        if isfile(f), im.ImageSource = f; end
        im.Layout.Row = 2; im.Layout.Column = 1;
        tp = uipanel(gl, 'Title', 'Weryfikacja', 'FontWeight', 'bold', 'BackgroundColor', 'w');
        tp.Layout.Row = 2; tp.Layout.Column = 2;
        tg = uigridlayout(tp, [3 1], 'RowHeight', {'fit', '1x', 40}, 'BackgroundColor', 'w');
        uilabel(tg, 'Text', ['Przycisk „Uruchom testy” wykonuje 40 testów poprawności: bilans energii i ładunku, ' ...
            'zbieżność, fazę CV, obserwator, kalibrację starzenia, metodę wieloskalową, regulatory LQI, H∞ i MRAC, filtr Kalmana, MPC oraz modele Simulink.'], 'WordWrap', 'on');
        t.log = uitextarea(tg, 'Editable', 'off', 'FontName', 'Consolas', 'FontSize', 11, ...
            'Value', {'Wynik testów pojawi się tutaj.'});
        action_button(tg, 'Uruchom testy', @run_tests_cb, S.navy);
        function run_tests_cb(~, ~)
            d = uiprogressdlg(app.fig, 'Title', 'Testy', 'Message', '40 testów, około minuty', 'Indeterminate', 'on');
            [txt, ok] = evalc('run_tests()');
            close(d);
            lines = strtrim(splitlines(txt));
            lines = lines(startsWith(lines, '[') | contains(lines, 'Wynik'));
            t.log.Value = lines;
            if ok, uialert(app.fig, 'Wszystkie testy zaliczone.', 'Testy', 'Icon', 'success'); end
        end
    end

    function R = requirement_rows()
        ok = char(10004); g = S.green;
        R = {ok, '<b>SOH ≥ 80% po 10 latach.</b> Opole 89,1%, Madryt 85,6%, Dubaj 81,5%. Typowy BMS w Dubaju 68,8%.', g
             ok, '<b>Utrzymanie pojemności.</b> Brak litowania anody. W Dubaju 11,6 roku do 80% SOH zamiast 4,1 roku (STD-100).', g
             ok, '<b>Sterowanie ładowaniem.</b> Prąd z potencjału anody, CC-CV 4,20 V, docelowy SOC 65 do 85%, podgrzewanie. Przy 0°C 21,7 min zamiast 46,7 min.', g
             ok, '<b>Nominalne temperatury.</b> Rdzeń przy szybkim ładowaniu do 32,4°C, w pracy do 33,0°C przez 10 lat.', g};
    end

    function fill_soh_table(h)
        f = fullfile(root, 'results', 'e05_lifetime_summary.csv');
        if ~isfile(f), h.Data = {'brak wyników, uruchom exp05_lifetime'}; return, end
        T = readtable(f, 'TextType', 'char');
        cl = {'Opole', 'Madryt', 'Dubaj'};
        V = nan(3, numel(long));
        for i = 1:3
            for j = 1:numel(long)
                r = strcmp(T.climate, clim{i}) & strcmp(T.strategy, long{j});
                if any(r), V(i, j) = T.SOH_10y_pct(r); end
            end
        end
        h.Data = [cl', arrayfun(@(x) num_pl(x, 1), V, 'UniformOutput', false)];
        h.ColumnName = [{'Klimat'}, values(S.short, long)];
        [ii, jj] = find(V < 80);
        if ~isempty(ii)
            addStyle(h, uistyle('BackgroundColor', [0.98 0.85 0.84], 'FontColor', S.red), 'cell', [ii, jj + 1]);
        end
        [ii, jj] = find(V >= 80);
        addStyle(h, uistyle('BackgroundColor', [0.86 0.94 0.90]), 'cell', [ii, jj + 1]);
    end

%% Zakładka: Szybkie ładowanie
    function t = tab_session()
        [side, main] = tab_frame('Szybkie ładowanie');
        main.RowHeight = {66, '1x', '1x', 130}; main.ColumnWidth = {'1x', '1x', 360};
        t.list = strategy_list(side, keys, {'STD_90', 'LIFE'});
        t.Ta = numeric_field(side, 'Temperatura otoczenia [°C]', 0, [-20 45]);
        t.s0 = numeric_field(side, 'SOC przy podłączeniu [%]', 20, [5 70]);
        t.s1 = numeric_field(side, 'SOC docelowy [%]', 80, [30 100]);
        t.drive = dropdown_field(side, 'Dojazd do ładowarki', {'15 min autostradą', 'bez dojazdu'}, {900, 0}, 900);
        t.nmod = dropdown_field(side, 'Pakiet', {'model skupiony', '4 moduły, stały przepływ', '4 moduły, rewersja co 120 s'}, {0, 1, 2}, 0);
        t.real = dropdown_field(side, 'Rzeczywista bateria', {'jak w modelu, stan znany', 'rezystancja +30%, SOC z EKF-AR'}, {1, 1.3}, 1);
        t.button = compute_button(side, @simulate_tab);
        kp = uigridlayout(main, [1 5], 'Padding', 0, 'ColumnSpacing', 8);
        kp.Layout.Column = [1 3];
        t.kpi = gobjects(1, 5);
        nm = {'Czas ładowania', 'Tc max', 'Potencjał anody min', 'Litowanie', 'Utrata pojemności'};
        for q = 1:5, t.kpi(q) = kpi_tile(kp, nm{q}); end
        t.ax = gobjects(1, 4);
        tt = {'Prąd pakietu [A]', 'Temperatura rdzenia [°C]', 'Potencjał anody [mV]', 'SOC [%]'};
        for q = 1:4
            t.ax(q) = uiaxes(main); t.ax(q).Layout.Row = 1 + ceil(q/2); t.ax(q).Layout.Column = 2 - mod(q, 2);
            title(t.ax(q), tt{q}); xlabel(t.ax(q), 'Czas od podłączenia [min]'); hold(t.ax(q), 'on'); grid(t.ax(q), 'on');
        end
        tw = uipanel(main, 'Title', 'Cyfrowy bliźniak pakietu', 'FontWeight', 'bold', 'BackgroundColor', 'w');
        tw.Layout.Row = [2 3]; tw.Layout.Column = 3;
        twg = uigridlayout(tw, [2 1], 'RowHeight', {26, '1x'}, 'BackgroundColor', 'w');
        t.twin_sel = uidropdown(twg, 'Items', {'-'}, 'ValueChangedFcn', @(~, ~) twin_select());
        t.twin_ax = uiaxes(twg); t.H = twin_init(t.twin_ax);
        t.tab = uitable(main, 'ColumnName', {'Strategia', 'Czas [min]', 'Tc,max [°C]', 'φ min [mV]', 'Litowanie [ppm]', 'Utrata [ppm]', 'Energia BTMS [kWh]'}, 'RowName', {});
        t.tab.Layout.Row = 4; t.tab.Layout.Column = [1 2];
        center_table(t.tab);
        pb = uigridlayout(main, [3 3], 'RowHeight', {22, 30, 30}, 'ColumnWidth', {'1x', '1x', '1x'}, 'Padding', 0);
        pb.Layout.Row = 4; pb.Layout.Column = 3;
        t.tlab = uilabel(pb, 'Text', 'Odtwarzanie: t = 0 min', 'FontWeight', 'bold'); t.tlab.Layout.Column = [1 3];
        t.slider = uislider(pb, 'Limits', [-15 30], 'Value', 0, 'MajorTicks', [], 'MinorTicks', [], ...
            'ValueChangingFcn', @(~, e) twin_time(e.Value), 'ValueChangedFcn', @(s, ~) twin_time(s.Value));
        t.slider.Layout.Column = [1 3];
        uibutton(pb, 'Text', 'Odtwórz', 'ButtonPushedFcn', @(~, ~) play(true), 'BackgroundColor', S.green, 'FontColor', 'w');
        uibutton(pb, 'Text', 'Pauza', 'ButtonPushedFcn', @(~, ~) play(false));
        uibutton(pb, 'Text', 'Od początku', 'ButtonPushedFcn', @(~, ~) twin_time(t.slider.Limits(1)));
        t.logs = {}; t.names = {}; t.cur = gobjects(1, 4);
        simulate_tab();

        function simulate_tab(~, ~)
            if nothing_selected(t.list), return, end
            play(false);
            clear_axes(t.ax); D = {};
            Q = P;
            if t.nmod.Value > 0, Q.n_mod = 4; Q.flow_rev_s = 120*(t.nmod.Value == 2); end
            o = struct('Ta', t.Ta.Value, 'soc_plug', t.s0.Value/100, 'soc_target', max(t.s1.Value, t.s0.Value + 5)/100, ...
                'drive_s', t.drive.Value);
            Qt = Q;                         % pakiet rzeczywisty, Q to model w sterowniku
            if t.real.Value > 1
                for f = {'R0_ref', 'R1_ref', 'R_an_ref'}, Qt.(f{1}) = t.real.Value*Q.(f{1}); end
                o.sensor = struct('off_I', 1, 'e_soc', -0.03);
            end
            t.logs = {}; t.names = {}; t.res = {};
            w = uiprogressdlg(app.fig, 'Title', 'Symulacja sesji', 'Indeterminate', 'on');
            for s = t.list.Value
                w.Message = S.label(s{1});
                [r, L] = simulate_session(Qt, strategy_config(Q, s{1}), o, Q);
                plot_strategy(t.ax(1), L.t/60, L.I, s{1}); plot_strategy(t.ax(2), L.t/60, L.Tc, s{1});
                plot_strategy(t.ax(3), L.t/60, 1000*L.phi, s{1}); plot_strategy(t.ax(4), L.t/60, 100*L.soc, s{1});
                if Q.n_mod > 1
                    plot(t.ax(2), L.t/60, L.Tc_hot, ':', 'Color', S.col(s{1}), 'LineWidth', 1.2, 'HandleVisibility', 'off');
                end
                D(end+1, :) = {S.short(s{1}), r.t_charge_min, r.Tc_max, r.phi_min_mV, r.Q_pl_ppm, r.dQ_ppm, r.E_TM_kWh}; %#ok<AGROW>
                t.logs{end+1} = L; t.names{end+1} = s{1}; t.res{end+1} = r;
            end
            close(w);
            limit_line(t.ax(2), 40); limit_line(t.ax(3), 0); legend(t.ax(1), 'Location', 'southeast');
            t.tab.Data = format_table(D);
            for ic = 1:4, t.cur(ic) = xline(t.ax(ic), 0, '-', 'Color', [0.2 0.2 0.2 0.6], 'LineWidth', 1, 'HandleVisibility', 'off'); end
            t.twin_sel.Items = values(S.short, t.names); t.twin_sel.ItemsData = 1:numel(t.names);
            t.twin_sel.Value = numel(t.names);
            twin_select();
        end
        function twin_select()
            i = t.twin_sel.Value; L = t.logs{i}; r = t.res{i};
            t.slider.Limits = [L.t(1) L.t(end)]/60;
            set_kpi(t.kpi(1), [num_pl(r.t_charge_min, 1) ' min'], r.done);
            set_kpi(t.kpi(2), [num_pl(r.Tc_max, 1) ' °C'], r.Tc_max < 40);
            set_kpi(t.kpi(3), [num_pl(r.phi_min_mV, 1) ' mV'], r.phi_min_mV >= 0);
            set_kpi(t.kpi(4), [num_pl(r.Q_pl_ppm, 0) ' ppm'], r.Q_pl_ppm < 1);
            set_kpi(t.kpi(5), [num_pl(r.dQ_ppm, 0) ' ppm'], r.dQ_ppm < 200);
            twin_time(L.t(end)/60);
        end
        function twin_time(tm)
            if isempty(t.logs), return, end
            L = t.logs{t.twin_sel.Value};
            tm = min(max(tm, L.t(1)/60), L.t(end)/60);
            [~, k] = min(abs(L.t/60 - tm));
            t.slider.Value = tm;
            for j = 1:4, if isgraphics(t.cur(j)), t.cur(j).Value = L.t(k)/60; end, end
            if L.t(k) < 0, ph = 'jazda do ładowarki'; else, ph = 'ładowanie'; end
            t.tlab.Text = sprintf('Odtwarzanie: t = %s min, %s', num_pl(L.t(k)/60, 1), ph);
            twin_update(t.H, L, k, t.Ta.Value, P);
        end
        function play(on)
            if ~isempty(app.timer) && isvalid(app.timer), stop(app.timer); delete(app.timer); end
            app.timer = [];
            if ~on || isempty(t.logs), return, end
            if t.slider.Value >= t.slider.Limits(2) - 0.05, t.slider.Value = t.slider.Limits(1); end
            stepm = diff(t.slider.Limits)/250;
            app.timer = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.04, 'TimerFcn', @tick);
            start(app.timer);
            function tick(~, ~)
                if ~isvalid(app.fig), return, end
                v = t.slider.Value + stepm;
                twin_time(v);
                if v >= t.slider.Limits(2), play(false); end
            end
        end
    end

%% Zakładka: Doba
    function t = tab_day()
        [side, main] = tab_frame('Doba');
        main.RowHeight = {'1x', '1x'}; main.ColumnWidth = {'1x', '1x'};
        t.list = strategy_list(side, long, {'STD_100', 'LIFE_ADAPT', 'LIFE_PRO'});
        t.cl = dropdown_field(side, 'Klimat', {'Opole', 'Madryt', 'Dubaj'}, clim, 'dubaj');
        t.src = dropdown_field(side, 'Model klimatu', {'sinusoida', 'normy 1991-2020'}, {'sinus', 'normy'}, 'sinus');
        t.m = numeric_field(side, 'Miesiąc', 7, [1 12]);
        t.trip = dropdown_field(side, 'Rodzaj dnia', {'roboczy', 'trasa z ładowaniem DC'}, {false, true}, false);
        t.ax = four_axes(main, {'Temperatura rdzenia [°C]', 'SOC [%]', 'Prąd pakietu [A]', 'Sterowanie termiczne u'}, 'Godzina');
        t.button = compute_button(side, @simulate_tab);
        simulate_tab();
        function simulate_tab(~, ~)
            if nothing_selected(t.list), return, end
            clear_axes(t.ax);
            C = climate_profile(t.cl.Value, t.src.Value); doy = (round(t.m.Value) - 0.5)*365/12;
            for s = t.list.Value
                cfg = strategy_config(P, s{1});
                st = init_state(ambient_temp(C, doy, 0, 0), cfg.soc_ac, 1);
                for d = 1:2
                    [st, ~, L] = simulate_day(P, P, cfg, st, C, doy, t.trip.Value && d == 2, 0, d == 2);
                end
                h = L(:, 1)/3600;
                plot_strategy(t.ax(1), h, L(:, 6), s{1}); plot_strategy(t.ax(2), h, 100*L(:, 8), s{1});
                plot_strategy(t.ax(3), h, L(:, 4), s{1}); plot_strategy(t.ax(4), h, L(:, 5), s{1});
            end
            plot(t.ax(1), h, L(:, 2), ':', 'Color', S.grey, 'DisplayName', 'otoczenie'); limit_line(t.ax(1), 40);
            set(t.ax, 'XLim', [0 24], 'XTick', 0:4:24); legend(t.ax(1), 'Location', 'best');
        end
    end

%% Zakładka: 10 lat
    function t = tab_life()
        [side, main] = tab_frame('10 lat');
        main.RowHeight = {'1x', '1x', 130}; main.ColumnWidth = {'1x', '1x'};
        t.list = strategy_list(side, long, {'STD_90', 'LIFE_ADAPT', 'LIFE_PRO'});
        t.cl = dropdown_field(side, 'Klimat', {'Opole', 'Madryt', 'Dubaj'}, clim, 'dubaj');
        t.src = dropdown_field(side, 'Model klimatu', {'sinusoida', 'normy 1991-2020'}, {'sinus', 'normy'}, 'sinus');
        t.km = numeric_field(side, 'Przebieg dzienny [km]', P.km_per_day, [10 120]);
        t.dc = numeric_field(side, 'Szybkie ładowania w miesiącu', P.dc_per_month, [0 10]);
        t.y = numeric_field(side, 'Horyzont [lata]', 10, [1 20]);
        t.ax = four_axes(main, {'SOH [%]', 'Poziom ochrony λ', 'Docelowy SOC ładowania AC [%]', 'Energia układu termicznego [kWh/mies.]'}, 'Lata');
        t.tab = uitable(main, 'ColumnName', {'Strategia', 'SOH [%]', 'Kalendarzowe [p.p.]', 'Cykliczne [p.p.]', 'Litowanie [p.p.]', 'Energia [kWh/rok]', 'Tc max w pracy [°C]'}, 'RowName', {});
        t.tab.Layout.Row = 3; t.tab.Layout.Column = [1 2];
        center_table(t.tab);
        t.button = compute_button(side, @simulate_tab);
        uilabel(side, 'Text', 'Jedna strategia liczy się od 5 do 60 s.', 'FontColor', S.grey, 'WordWrap', 'on');
        text(t.ax(1), 0.5, 0.5, 'Wybierz strategie i kliknij „Oblicz”', 'Units', 'normalized', ...
            'HorizontalAlignment', 'center', 'FontSize', 14, 'Color', S.grey);
        function simulate_tab(~, ~)
            if nothing_selected(t.list), return, end
            clear_axes(t.ax); D = {};
            Q = P; Q.km_per_day = t.km.Value; Q.dc_per_month = round(t.dc.Value);
            C = climate_profile(t.cl.Value, t.src.Value);
            w = uiprogressdlg(app.fig, 'Title', 'Symulacja eksploatacji', 'Indeterminate', 'on');
            for s = t.list.Value
                w.Message = [S.label(s{1}) ', ' C.name];
                [M, i] = simulate_lifetime(Q, s{1}, C, struct('years', round(t.y.Value)));
                plot_strategy(t.ax(1), [0; M.t_years], 100*[1; M.SOH], s{1});
                if any(~isnan(M.lambda)) && ~strcmp(s{1}, 'STD_100') && ~strcmp(s{1}, 'STD_90')
                    plot_strategy(t.ax(2), M.t_years, M.lambda, s{1});
                end
                plot_strategy(t.ax(3), M.t_years, 100*M.soc_ac, s{1}); plot_strategy(t.ax(4), M.t_years, M.E_TM_kWh, s{1});
                D(end+1, :) = {S.short(s{1}), 100*i.SOH_10y, 100*i.Q_cal, 100*i.Q_cyc, 100*i.Q_pl, i.E_TM_kWh_year, max(M.Tc_max_active)}; %#ok<AGROW>
            end
            close(w);
            limit_line(t.ax(1), 80); legend(t.ax(1), 'Location', 'southwest');
            plot(t.ax(1), [0; M.t_years], 100*soh_reference(P, [0; M.t_years]), '--', 'Color', S.grey, 'DisplayName', 'trajektoria odniesienia');
            t.ax(2).YLim = [0 1.05];
            t.tab.Data = format_table(D);
            low = find([D{:, 2}] < 80);
            removeStyle(t.tab); center_table(t.tab);
            if ~isempty(low)
                addStyle(t.tab, uistyle('FontColor', S.red, 'FontWeight', 'bold'), 'cell', [low(:), repmat(2, numel(low), 1)]);
            end
        end
    end

%% Zakładka: Regulator GS
    function t = tab_gs()
        [side, main] = tab_frame('Regulator GS');
        main.RowHeight = {'1x', '1x'}; main.ColumnWidth = {'1x', '1x'};
        w = logspace(-5, -1, 300);
        uilabel(side, 'Text', 'Punkt pracy ρ = Ts - Tchill [K]', 'FontWeight', 'bold');
        t.rho = uislider(side, 'Limits', [4 25], 'Value', 6, 'MajorTicks', [4 8 12 17 21 25], ...
            'ValueChangingFcn', @(~, e) update(e.Value), 'ValueChangedFcn', @(s, ~) update(s.Value));
        t.info = uilabel(side, 'Text', '', 'WordWrap', 'on', 'Interpreter', 'html', 'VerticalAlignment', 'top');
        t.info.Layout.Row = [3 16];
        side.RowHeight{2} = 44;
        t.ax = gobjects(1, 4);
        tt = {'Moduł pętli otwartej |L(jω)|', 'Odpowiedź Tc na skok strat o 1 kW', 'Mnożnik nastaw k(ρ) = 17/ρ', 'Pulsacja odcięcia ω_c(ρ)'};
        for k = 1:4
            t.ax(k) = uiaxes(main); title(t.ax(k), tt{k}); hold(t.ax(k), 'on'); grid(t.ax(k), 'on');
        end
        rr = 4:0.25:25; wc = zeros(numel(rr), 2);
        for i = 1:numel(rr)
            for g = 0:1, R = thermal_loop(P, rr(i), g, w); wc(i, g+1) = R.wc; end
        end
        kk = arrayfun(@(r) min(P.gs_max, max(P.gs_min, P.rho0/r)), rr);
        plot(t.ax(3), rr, kk, 'Color', S.green, 'DisplayName', 'GS'); yline(t.ax(3), 1, '--', 'Color', S.purple, 'DisplayName', 'PI');
        plot(t.ax(4), rr, 1e3*wc(:, 1), '--', 'Color', S.purple, 'DisplayName', 'PI');
        plot(t.ax(4), rr, 1e3*wc(:, 2), 'Color', S.green, 'DisplayName', 'GS');
        xlabel(t.ax(3), 'ρ [K]'); xlabel(t.ax(4), 'ρ [K]'); ylabel(t.ax(4), 'ω_c [mrad/s]'); ylabel(t.ax(3), 'k');
        legend(t.ax(4), 'Location', 'southeast'); legend(t.ax(3), 'Location', 'northeast');
        t.m3 = plot(t.ax(3), NaN, NaN, 'o', 'MarkerSize', 9, 'MarkerFaceColor', S.orange, 'MarkerEdgeColor', 'k', 'HandleVisibility', 'off');
        t.m4 = plot(t.ax(4), [NaN NaN], [NaN NaN], 'o', 'MarkerSize', 9, 'MarkerFaceColor', S.orange, 'MarkerEdgeColor', 'k', 'HandleVisibility', 'off');
        set(t.ax(1), 'XScale', 'log', 'YScale', 'log'); xlabel(t.ax(1), 'ω [rad/s]');
        yline(t.ax(1), 1, 'k:', 'HandleVisibility', 'off');
        t.L = [plot(t.ax(1), w, w, '--', 'Color', S.purple, 'DisplayName', 'PI'), plot(t.ax(1), w, w, 'Color', S.green, 'DisplayName', 'GS')];
        t.wl = [xline(t.ax(1), 1e-3, ':', 'Color', S.purple, 'HandleVisibility', 'off'), xline(t.ax(1), 1e-3, ':', 'Color', S.green, 'HandleVisibility', 'off')];
        legend(t.ax(1), 'Location', 'southwest');
        t.y = [plot(t.ax(2), 0, 0, '--', 'Color', S.purple, 'DisplayName', 'PI'), plot(t.ax(2), 0, 0, 'Color', S.green, 'DisplayName', 'GS')];
        xlabel(t.ax(2), 'Czas [min]'); ylabel(t.ax(2), 'ΔTc [K]'); legend(t.ax(2), 'Location', 'northeast'); xlim(t.ax(2), [0 120]);
        update(6);
        function update(rho)
            R0 = thermal_loop(P, rho, 0, w, [], 1000); R1 = thermal_loop(P, rho, 1, w, [], 1000);
            set(t.L(1), 'YData', abs(R0.L)); set(t.L(2), 'YData', abs(R1.L));
            t.wl(1).Value = R0.wc; t.wl(2).Value = R1.wc;
            set(t.y(1), 'XData', R0.t/60, 'YData', R0.y); set(t.y(2), 'XData', R1.t/60, 'YData', R1.y);
            set(t.m3, 'XData', rho, 'YData', R1.k);
            set(t.m4, 'XData', [rho rho], 'YData', 1e3*[R0.wc R1.wc]);
            t.info.Text = sprintf(['<p>ρ = <b>%s K</b>, mnożnik k = <b>%s</b></p>' ...
                '<p><b>PI stały:</b> Kp = %s, Ki = %s·10⁻⁶<br>ω<sub>c</sub> = %s mrad/s, zapas fazy %s°<br>szczyt ΔTc = %s K</p>' ...
                '<p><b>GS:</b> Kp = %s, Ki = %s·10⁻⁶<br>ω<sub>c</sub> = %s mrad/s, zapas fazy %s°<br>szczyt ΔTc = %s K</p>' ...
                '<p>Wzmocnienie obiektu dQ/du = Gcool·ρ maleje, gdy powierzchnia stygnie. GS mnoży nastawy przez 17/ρ, ' ...
                'więc pętla ma tę samą pulsację odcięcia dla ρ od 5,7 do 17 K. Przesuń suwak w lewo.</p>'], ...
                num_pl(rho, 1), num_pl(R1.k, 2), num_pl(R0.Kp, 4), num_pl(1e6*R0.Ki, 1), num_pl(1e3*R0.wc, 2), num_pl(R0.pm, 1), num_pl(R0.peak, 2), ...
                num_pl(R1.Kp, 4), num_pl(1e6*R1.Ki, 1), num_pl(1e3*R1.wc, 2), num_pl(R1.pm, 1), num_pl(R1.peak, 2));
        end
    end

%% Zakładka: Metody sterowania
    function t = tab_regulators()
        [side, main] = tab_frame('Metody sterowania');
        main.RowHeight = {'1x', '1x', 205}; main.ColumnWidth = {'1x', '1x'};
        G = S.reg;
        uilabel(side, 'Text', 'Regulatory (Ctrl, aby wybrać kilka)', 'FontWeight', 'bold');
        t.list = uilistbox(side, 'Items', {'PI (wykład)', 'GS (wykład)', 'GS-FF (projekt)', 'LQI (optymalny)', ...
            'H∞ (odporny)', 'SMC (ślizgowy)', 'MRAC (adaptacyjny)'}, 'ItemsData', G.keys, 'Multiselect', 'on', ...
            'Value', {'GS_FF', 'LQI', 'HINF', 'MRAC'});
        t.eff = numeric_field(side, 'Sprawność chłodzenia po awarii [%]', 60, [10 100]);
        t.pack = dropdown_field(side, 'Rzeczywisty pakiet', {'nominalny', 'gorsze chłodzenie (−20%)', 'lepsze chłodzenie (+20%)'}, {1, 0.8, 1.2}, 1);
        t.lag = numeric_field(side, 'Stała czasowa napędu [s]', 15, [0 60]);
        t.noise = numeric_field(side, 'Szum czujnika Ts [mK]', 50, [0 300]);
        t.gam = numeric_field(side, 'Szybkość adaptacji MRAC [x]', 1, [0 20]);
        t.ax = four_axes(main, {'Temperatura rdzenia Tc [°C]', 'Uchyb Tc - Tref po awarii [K]', 'Sterowanie chłodzeniem u', 'Estymata sprawności chłodzenia, MRAC [%]'}, 'Czas [min]');
        t.tab = uitable(main, 'ColumnName', {'Regulator', 'RMS uchybu [K]', 'Uchyb po skoku strat [K]', 'Uchyb po awarii [K]', 'Zmienność u [1/h]', 'Nasycenie [%]'}, 'RowName', {});
        t.tab.Layout.Row = 3; t.tab.Layout.Column = [1 2];
        center_table(t.tab);
        t.button = compute_button(side, @simulate_tab);
        simulate_tab();
        function simulate_tab(~, ~)
            if nothing_selected(t.list), return, end
            clear_axes(t.ax); Z = {};
            D = design_regulators(P, struct('gam', 0.025*t.gam.Value));
            sc = bench_scenario(t.eff.Value/100); m = sc.t/60; g = t.pack.Value;
            for s = t.list.Value
                c = find(strcmp(G.keys, s{1}));
                L = simulate_bench(P, D, s{1}, sc, [g g 1 1 1 t.lag.Value t.noise.Value/1000]);
                q = bench_metrics(L, sc); o = {'Color', G.col{c}, 'LineWidth', 1.6, 'DisplayName', G.short{c}};
                plot(t.ax(1), m, L.Tc, o{:}); plot(t.ax(2), m, L.Tc - sc.Tref, o{:}); plot(t.ax(3), m, L.u, o{:});
                if strcmp(s{1}, 'MRAC'), plot(t.ax(4), m, 100*L.eta, o{:}); end
                Z(end+1, :) = [G.short(c), cellfun(@(x) num_pl(x, 2), {q.rms_load, q.peak_load, q.peak_fault}, 'UniformOutput', false), ...
                    cellfun(@(x) num_pl(x, 1), {q.activity, q.saturated}, 'UniformOutput', false)]; %#ok<AGROW>
            end
            stairs(t.ax(1), m, sc.Tref, 'k--', 'LineWidth', 1, 'DisplayName', 'Tref');
            stairs(t.ax(4), m, 100*g*sc.theta, 'k--', 'LineWidth', 1.2, 'DisplayName', 'wartość rzeczywista');
            set(t.ax([1 3 4]), 'XLim', [0 180], 'XTick', 0:20:180); t.ax(2).XLim = [118 150]; t.ax(3).YLim = [0 1.02];
            legend(t.ax(1), 'Location', 'northeast'); legend(t.ax(4), 'Location', 'southwest');
            t.tab.Data = Z;
        end
    end

%% Zakładka: Estymacja
    function t = tab_estimation()
        [side, main] = tab_frame('Estymacja');
        side.RowHeight = [repmat({20, 26}, 1, 6), {'1x', 8, 8, 46}];
        main.RowHeight = {'1x', '1x', 116}; main.ColumnWidth = {'1x', '1x'};
        t.r = numeric_field(side, 'Rzeczywista rezystancja [% modelu]', 125, [70 150]);
        t.e = numeric_field(side, 'Błąd początkowy SOC [p.p.]', -15, [-30 30]);
        t.b = numeric_field(side, 'Przesunięcie czujnika prądu [A]', 2, [-5 5]);
        t.g = numeric_field(side, 'Błąd wzmocnienia czujnika prądu [%]', 0.5, [-3 3]);
        t.v = numeric_field(side, 'Przesunięcie pomiaru napięcia [mV]', 0, [-20 20]);
        t.Ta = numeric_field(side, 'Temperatura otoczenia [°C]', 20, [-20 45]);
        uilabel(side, 'Text', ['Przejazd 45 min, postój 10 min i ładowanie DC. Filtr EKF-AR szacuje SOC, przesunięcie czujnika prądu ' ...
            'i rezystancję. Adaptuje wariancję pomiaru i tłumi próbki odstające (1%). Zwykły EKF zna tylko SOC i napięcie V1.'], ...
            'WordWrap', 'on', 'VerticalAlignment', 'top', 'FontColor', S.grey);
        t.ax = four_axes(main, {'SOC [%]', 'Błąd SOC [p.p.]', 'Mnożnik rezystancji', 'Przesunięcie czujnika prądu [A]'}, 'Czas [min]');
        t.tab = uitable(main, 'ColumnName', {'Estymator', 'RMSE po 10 min [p.p.]', 'Największy błąd po 10 min [p.p.]', 'Błąd na końcu [p.p.]'}, 'RowName', {});
        t.tab.Layout.Row = 3; t.tab.Layout.Column = [1 2]; center_table(t.tab);
        t.button = compute_button(side, @simulate_tab);
        simulate_tab();
        function simulate_tab(~, ~)
            nm = {'całkowanie prądu', 'EKF', 'EKF-AR'}; cl = {S.grey, S.orange, S.blue}; D = cell(3, 4);
            L = simulate_estimation(P, struct('Ta', t.Ta.Value, 'r_scale', t.r.Value/100, 'sensor', struct('e_soc', t.e.Value/100, ...
                'off_I', t.b.Value, 'gain_I', t.g.Value/100, 'off_V', t.v.Value/1000, 'p_out', 0.01)));
            m = L.t/60; w = L.t > 600; e = 100*(L.soc_hat - L.soc);
            clear_axes(t.ax);
            fill(t.ax(2), [m; flipud(m)], 200*[L.sd; -flipud(L.sd)], S.blue, 'FaceAlpha', 0.15, 'EdgeColor', 'none', 'DisplayName', '±2σ filtru EKF-AR');
            for j = 1:3
                plot(t.ax(1), m, 100*L.soc_hat(:, j), 'Color', cl{j}, 'LineWidth', 1.8, 'DisplayName', nm{j});
                plot(t.ax(2), m, e(:, j), 'Color', cl{j}, 'LineWidth', 1.8, 'DisplayName', nm{j});
                D(j, :) = {nm{j}, num_pl(rms(e(w, j)), 2), num_pl(max(abs(e(w, j))), 2), num_pl(e(end, j), 2)};
            end
            plot(t.ax(1), m, 100*L.soc, 'k--', 'LineWidth', 1.4, 'DisplayName', 'prawda'); legend(t.ax(1), 'Location', 'southwest');
            t.ax(2).YLim = [-5 5]; legend(t.ax(2), 'Location', 'southwest');
            plot(t.ax(3), m, L.r, 'Color', S.blue, 'LineWidth', 1.8); yline(t.ax(3), t.r.Value/100, 'k--');
            plot(t.ax(4), m, L.b, 'Color', S.blue, 'LineWidth', 1.8); yline(t.ax(4), t.b.Value, 'k--');
            t.ax(3).YLim = [min(0.6, t.r.Value/100 - 0.1), max(1.6, t.r.Value/100 + 0.1)]; t.ax(4).YLim = t.b.Value + [-3 3];
            set(t.ax, 'XLim', [0 m(end)]); t.tab.Data = D;
        end
    end

%% Zakładka: Anoda
    function t = tab_anode()
        [side, main] = tab_frame('Anoda');
        main.RowHeight = {'1x'}; main.ColumnWidth = {'1.25x', '1x'};
        uilabel(side, 'Text', 'Temperatura ogniwa [°C]', 'FontWeight', 'bold');
        t.T = uislider(side, 'Limits', [-20 45], 'Value', 0, 'MajorTicks', -20:10:40, ...
            'ValueChangingFcn', @(~, e) slide(e.Value, []), 'ValueChangedFcn', @(~, ~) slide([], []));
        uilabel(side, 'Text', 'SOC [%]', 'FontWeight', 'bold');
        t.soc = uislider(side, 'Limits', [5 95], 'Value', 80, 'MajorTicks', 10:20:90, ...
            'ValueChangingFcn', @(~, e) slide([], e.Value), 'ValueChangedFcn', @(~, ~) slide([], []));
        t.soh = dropdown_field(side, 'Stan zdrowia', {'nowa (100%)', 'SOH 90%', 'SOH 80%'}, {1, 0.9, 0.8}, 1);
        t.soh.ValueChangedFcn = @(~, ~) redraw();
        t.info = uilabel(side, 'Text', '', 'WordWrap', 'on', 'Interpreter', 'html', 'VerticalAlignment', 'top');
        t.info.Layout.Row = [7 16];
        side.RowHeight{2} = 56; side.RowHeight{4} = 56;
        t.ax = [uiaxes(main), uiaxes(main)];
        redraw();
        function redraw()
            Tg = -20:1:45; sg = 0.05:0.025:0.95; M = zeros(numel(sg), numel(Tg));
            for i = 1:numel(sg)
                for j = 1:numel(Tg), M(i, j) = imax_C(Tg(j), sg(i)); end
            end
            a = t.ax(1); cla(a); hold(a, 'on');
            imagesc(a, Tg, 100*sg, min(M, 4)); set(a, 'YDir', 'normal'); axis(a, 'tight');
            colormap(a, parula); cb = colorbar(a); cb.Label.String = 'Bezpieczny prąd [C]';
            contour(a, Tg, 100*sg, M, [0.29 0.5 1 1.71 3], 'k', 'ShowText', 'on', 'LabelSpacing', 400);
            xlabel(a, 'Temperatura ogniwa [°C]'); ylabel(a, 'SOC [%]');
            title(a, 'Największy prąd bez litowania anody (zapas 15 mV)');
            t.mk = plot(a, NaN, NaN, 'o', 'MarkerSize', 12, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', 'k', 'LineWidth', 2);
            b = t.ax(2); cla(b); hold(b, 'on'); grid(b, 'on');
            t.phi = plot(b, NaN, NaN, 'Color', S.blue);
            t.imk = plot(b, NaN, NaN, 'o', 'MarkerSize', 9, 'MarkerFaceColor', S.orange, 'MarkerEdgeColor', 'k');
            yline(b, 0, '--', 'litowanie poniżej 0 V', 'Color', S.red, 'LabelHorizontalAlignment', 'right');
            xline(b, 300/P.Q_pack_Ah, ':', 'limit 300 A', 'Color', S.grey);
            xlabel(b, 'Prąd ładowania [C]'); ylabel(b, 'φ_{an} [mV]'); title(b, 'Potencjał anody w funkcji prądu');
            xlim(b, [0 3]);
            update(t.T.Value, t.soc.Value);
        end
        function slide(T, soc)
            if isempty(T), T = t.T.Value; end
            if isempty(soc), soc = t.soc.Value; end
            update(T, soc);
        end
        function update(T, soc)
            s = soc/100; I = linspace(0, 3, 200);
            [~, ~, Ran] = cell_resistance(P, T, s, t.soh.Value);
            phi = 1000*(anode_ocp(P, s) - I*P.Q_cell_Ah*Ran);
            im = imax_C(T, s);
            set(t.mk, 'XData', T, 'YData', soc);
            set(t.phi, 'XData', I, 'YData', phi);
            set(t.imk, 'XData', im, 'YData', 1000*P.phi_margin);
            t.ax(2).YLim = [-150, 1000*anode_ocp(P, 0.05) + 20];
            t.info.Text = sprintf(['<p style="font-size:15px">Bezpieczny prąd: <b>%sC</b> (%s A na pakiet)</p>' ...
                '<p>Potencjał anody bez prądu: %s mV<br>Rezystancja anody ogniwa: %s mΩ</p>' ...
                '<p>Przy SOC 80%% anoda pracuje około 100 mV nad potencjałem litu. W zimnie rezystancja anody rośnie, ' ...
                'więc bezpieczny prąd spada: 1,85C w 25°C, tylko 0,29C w 0°C. Strategia LIFE liczy ten limit co sekundę.</p>'], ...
                num_pl(im, 2), num_pl(im*P.Q_pack_Ah, 0), num_pl(1000*anode_ocp(P, s), 1), num_pl(1000*Ran, 1));
        end
        function c = imax_C(T, s)
            [~, ~, Ran] = cell_resistance(P, T, s, t.soh.Value);
            c = max(0, (anode_ocp(P, s) - P.phi_margin)/Ran/P.Q_cell_Ah);
        end
    end

%% Zakładka: Simulink
    function t = tab_simulink()
        [side, main] = tab_frame('Simulink');
        side.RowHeight = [repmat({20, 26}, 1, 6), {'1x', 40, 8, 46}];
        main.RowHeight = {'1.25x', '1x', 150}; main.ColumnWidth = {'1x', '1x'};
        md = {'btms_bloki', 'btms_regulatory', 'btms_10_lat', 'btms_estymator'}; t.name = md;
        par = struct('keys', {{'LIFE', 'GS_SAFE', 'GS', 'PI', 'STD_90', 'STD_100'}, S.reg.keys, {'LIFE_PRO', 'LIFE_ADAPT', 'LIFE', 'STD_90', 'STD_100'}, {-0.15, -0.05, 0, 0.10}}, ...
            'names', {{'LIFE', 'GS-SAFE', 'GS', 'PI', 'STD-90', 'STD-100'}, S.reg.short, {'LIFE-PRO', 'LIFE-ADAPT', 'LIFE', 'STD-90', 'STD-100'}, {'−15 p.p.', '−5 p.p.', 'bez błędu', '+10 p.p.'}}, ...
            'lab', {'Strategia', 'Regulator', 'Strategia', 'Błąd początkowy SOC'}, ...
            'tx', {{'Temperatura otoczenia [°C]', 'Dojazd do ładowarki [min]'}, {'Sprawność chłodzenia po awarii [%]', 'Stała czasowa napędu [s]'}, {'Rzeczywiste starzenie [% modelu]', 'Błąd czujnika prądu [%]'}, {'Rzeczywista rezystancja [% modelu]', 'Przesunięcie czujnika prądu [A]'}}, ...
            'lim', {[-10 40; 0 30], [10 100; 1 60], [50 150; -5 5], [70 150; -5 5]}, 'val', {[0 15], [60 15], [100 0], [125 2]}, ...
            'pic', {{'e22_simulink_bloki', 'e22_simulink_pakiet', 'e22_simulink_regulator', 'e22_simulink_starzenie'}, ...
                {'e24_simulink_bloki', 'e24_simulink_mrac', 'e24_simulink_lqi'}, ...
                {'e25_simulink_bloki', 'e25_simulink_rls', 'e25_simulink_pi', 'e25_simulink_starzenie'}, ...
                {'e26_simulink_bloki', 'e26_simulink_filtr', 'e26_simulink_wzmocnienie', 'e26_simulink_predykcja'}}, ...
            'pn', {{'cały model', 'pakiet 96s50p', 'regulator GS-PI', 'starzenie w sesji'}, {'cały model', 'regulator MRAC', 'regulator LQI i H∞'}, ...
                {'cały model', 'estymator RLS', 'regulator PI poziomu ochrony', 'starzenie'}, {'cały model', 'filtr Kalmana EKF-AR', 'wzmocnienie i waga Hubera', 'predykcja'}});
        t.model = dropdown_field(side, 'Model z bloczków', {'Sesja szybkiego ładowania', 'Regulatory chłodzenia', 'Pętla SOH, 10 lat', 'Estymator SOC (filtr Kalmana)'}, {1, 2, 3, 4}, 1);
        t.st = dropdown_field(side, 'Strategia', par(1).names, par(1).keys, 'LIFE');
        ls = findobj(side, 'Text', 'Strategia');
        t.cl = dropdown_field(side, 'Klimat (tylko pętla SOH)', {'Opole', 'Madryt', 'Dubaj'}, clim, 'dubaj');
        l1 = uilabel(side); t.p1 = uispinner(side);
        l2 = uilabel(side); t.p2 = uispinner(side);
        t.pic = dropdown_field(side, 'Pokaż schemat', par(1).pn, par(1).pic, par(1).pic{1});
        t.info = uilabel(side, 'Text', '', 'WordWrap', 'on', 'VerticalAlignment', 'top', 'FontColor', S.grey);
        t.open = action_button(side, 'Otwórz model w Simulinku', @open_model, S.blue); t.open.Layout.Row = 14;
        t.button = compute_button(side, @simulate_tab); t.button.Text = 'Uruchom symulację';
        t.img = uiimage(main, 'ScaleMethod', 'fit'); t.img.Layout.Row = 1; t.img.Layout.Column = [1 2];
        for k = 2:-1:1
            t.ax(k) = uiaxes(main); t.ax(k).Layout.Row = 2; t.ax(k).Layout.Column = k; hold(t.ax(k), 'on'); grid(t.ax(k), 'on');
        end
        t.tab = uitable(main, 'ColumnName', {'Wielkość', 'Simulink', 'Skrypt MATLAB'}, 'RowName', {});
        t.tab.Layout.Row = 3; t.tab.Layout.Column = [1 2]; center_table(t.tab);
        t.model.ValueChangedFcn = @(~, ~) choose_model(); t.pic.ValueChangedFcn = @(~, ~) show_picture();
        ekf_log = []; choose_model();
        function choose_model()
            q = par(t.model.Value);
            set(t.st, 'Items', q.names, 'ItemsData', q.keys, 'Value', q.keys{1});
            ls.Text = q.lab; if t.model.Value == 2, t.st.Value = 'MRAC'; end
            l1.Text = q.tx{1}; l2.Text = q.tx{2};
            set_spinner(t.p1, q.lim(1, :), q.val(1)); set_spinner(t.p2, q.lim(2, :), q.val(2));
            t.cl.Enable = matlab.lang.OnOffSwitchState(t.model.Value == 3);
            set(t.pic, 'Items', q.pn, 'ItemsData', q.pic, 'Value', q.pic{1}); show_picture();
            tx = {'Sesja od 20 do 80% SOC: pakiet, limit prądu, GS-PI, obserwator i starzenie. Czas ciągły, ode45.', ...
                'Skoki strat, zmiana Tref i awaria chłodzenia w 120. minucie. Czas ciągły, ode45.', ...
                'Starzenie, pomiar pojemności, estymator RLS i regulator PI. Krok 1 miesiąc.', ...
                'Jazda, postój i ładowanie DC. Ogniwo, czujniki i filtr EKF-AR z 4 stanami. Krok 1 s.'};
            t.info.Text = ['Model ' md{t.model.Value} '. ' tx{t.model.Value} ' Tylko standardowe bloki, bez MATLAB Function. Pierwsze uruchomienie trwa dłużej, bo Simulink kompiluje model.'];
            clear_axes(t.ax); arrayfun(@(a) legend(a, 'off'), t.ax); title(t.ax, ''); t.tab.Data = {};
        end
        function set_spinner(h, lim, v)
            h.Limits = [-inf inf]; h.Value = v; h.Limits = lim;
        end
        function show_picture()
            f = fullfile(root, 'figures', [t.pic.Value '.png']);
            if isfile(f), t.img.ImageSource = f; end
        end
        function ok = simulink_ready()
            ok = license('test', 'Simulink') && ~isempty(ver('simulink'));
            if ~ok, uialert(app.fig, 'Ta zakładka wymaga Simulinka.', 'Brak Simulinka'); end
        end
        function set_parameters()
            a = t.p1.Value; b = t.p2.Value; s = t.st.Value;
            switch t.model.Value
                case 1, btms_blocks_params(a, s, 1, 60*b);
                case 2, sb = bench_blocks_params(s, a/100); sb.tau = b; assignin('base', 'sb', sb);
                case 3, soh_blocks_params(s, t.cl.Value, a/100, b/100);
                case 4, [~, ekf_log] = ekf_blocks_params(a/100, b, s);
            end
        end
        function open_model(~, ~)
            if ~simulink_ready(), return, end
            try
                set_parameters(); [ok, msg] = open_model(md{t.model.Value});
                if ~ok, uialert(app.fig, [msg ' Schemat pokazuje lista „Pokaż schemat”.'], 'Simulink', 'Icon', 'warning'); end
            catch err
                uialert(app.fig, err.message, 'Simulink');
            end
        end
        function simulate_tab(~, ~)
            if ~simulink_ready(), return, end
            w = uiprogressdlg(app.fig, 'Title', 'Simulink', 'Message', ['Symulacja modelu ' md{t.model.Value}], 'Indeterminate', 'on');
            done = onCleanup(@() close(w));
            try
                set_parameters(); load_system(fullfile(root, 'simulink', [md{t.model.Value} '.slx']));
                so = sim(md{t.model.Value});
                clear_axes(t.ax);
                switch t.model.Value
                    case 1, show_session(so);
                    case 2, show_bench(so);
                    case 3, show_years(so);
                    case 4, show_filter(so);
                end
            catch err
                uialert(app.fig, err.message, 'Simulink');
            end
        end
        function pair(a, x1, y1, x2, y2, c, name)
            plot(a, x1, y1, 'Color', c, 'LineWidth', 3, 'DisplayName', [name ', Simulink']);
            plot(a, x2, y2, 'k--', 'LineWidth', 1, 'DisplayName', 'skrypt MATLAB');
        end
        function axis_text(k, x, y, tt, loc)
            xlabel(t.ax(k), x); ylabel(t.ax(k), y); title(t.ax(k), tt); axis(t.ax(k), 'auto'); legend(t.ax(k), 'Location', loc);
        end
        function rows = compare(names, a, b, d)
            rows = [names(:), arrayfun(@(x) num_pl(x, d), a(:), 'UniformOutput', false), arrayfun(@(x) num_pl(x, d), b(:), 'UniformOutput', false)];
        end
        function show_session(so)
            dr = 60*t.p2.Value; s = t.st.Value;
            [q, L] = simulate_session(P, strategy_config(P, s), struct('Ta', t.p1.Value, 'drive_s', dr, 'soc_plug', 0.20, 'dt', 1));
            x = (so.log_t - dr)/60; ch = x >= 0;
            pair(t.ax(1), x, so.log_Tc, L.t/60, L.Tc, S.col(s), 'Tc'); pair(t.ax(2), x, so.log_I, L.t/60, L.I, S.col(s), 'prąd');
            axis_text(1, 'Czas od podłączenia [min]', 'Tc [°C]', 'Temperatura rdzenia', 'southeast');
            axis_text(2, 'Czas od podłączenia [min]', 'Prąd [A]', 'Prąd pakietu', 'southeast'); t.ax(2).YLim = [min([L.I(:); 0]) - 20, 330];
            t.tab.Data = compare({'Czas ładowania [min]', 'Tc,max [°C]', 'Najmniejszy potencjał anody [mV]', 'Utrata pojemności w sesji [ppm]'}, ...
                [x(end), max(so.log_Tc(ch)), 1000*min(so.log_phi(ch & so.log_I > 1)), so.log_dQ(end)], [q.t_charge_min, q.Tc_max, q.phi_min_mV, q.dQ_ppm], 2);
        end
        function show_bench(so)
            s = t.st.Value; c = strcmp(S.reg.keys, s); sc = bench_scenario(t.p1.Value/100);
            L = simulate_bench(P, design_regulators(P), s, sc, [1 1 1 1 1 t.p2.Value 0]);
            [x, i] = unique(so.log_t, 'last'); Q = struct('Tc', interp1(x, so.log_Tc(i), sc.t), 'u', interp1(x, so.log_u(i), sc.t));
            pair(t.ax(1), sc.t/60, Q.Tc, sc.t/60, L.Tc, S.reg.col{c}, 'Tc'); pair(t.ax(2), sc.t/60, Q.u, sc.t/60, L.u, S.reg.col{c}, 'u');
            axis_text(1, 'Czas [min]', 'Tc [°C]', 'Temperatura rdzenia', 'northeast'); axis_text(2, 'Czas [min]', 'u', 'Sterowanie chłodzeniem', 'southeast');
            a = bench_metrics(Q, sc); b = bench_metrics(L, sc);
            t.tab.Data = compare({'RMS uchybu [K]', 'Największy uchyb po skoku strat [K]', 'Największy uchyb po awarii [K]'}, ...
                [a.rms_load a.peak_load a.peak_fault], [b.rms_load b.peak_load b.peak_fault], 3);
            if strcmp(s, 'MRAC'), t.tab.Data(end+1, :) = compare({'Estymata sprawności chłodzenia na końcu [%]'}, 100*so.log_eta(end), 100*L.eta(end), 3); end
        end
        function show_years(so)
            s = t.st.Value; Q = P; Q.k_cal = P.k_cal*t.p1.Value/100; Q.k_cyc = P.k_cyc*t.p1.Value/100;
            L = simulate_lifetime(Q, s, t.cl.Value, struct('gain_bias', t.p2.Value/100));
            pair(t.ax(1), so.log_t, 100*so.log_SOH, L.t_years, 100*L.SOH, S.col(s), 'SOH'); limit_line(t.ax(1), 80);
            axis_text(1, 'Lata', 'SOH [%]', 'Stan zdrowia baterii', 'southwest'); t.ax(1).YLim = [min(78, 100*min(L.SOH) - 1), 100];
            if endsWith(s, {'ADAPT', 'PRO'}), pair(t.ax(2), so.log_t, so.log_lambda, L.t_years, L.lambda, S.col(s), 'λ'); axis_text(2, 'Lata', 'λ', 'Poziom ochrony', 'best'); t.ax(2).YLim = [-0.03 1.05];
            else, pair(t.ax(2), so.log_t, so.log_E, L.t_years, L.E_TM_kWh, S.col(s), 'energia'); axis_text(2, 'Lata', 'kWh na miesiąc', 'Energia układu termicznego', 'best');
            end
            ty = @(v) nnz(v >= P.SOH_EOL)/12;
            t.tab.Data = compare({'SOH po 10 latach [%]', 'Lata z SOH co najmniej 80%', 'Tc,max w pracy [°C]', 'Energia układu termicznego [kWh/rok]'}, ...
                [100*so.log_SOH(end), ty(so.log_SOH), max(so.log_Tmax), sum(so.log_E)/10], [100*L.SOH(end), ty(L.SOH), max(L.Tc_max_active), sum(L.E_TM_kWh)/10], 2);
        end
        function show_filter(so)
            L = ekf_log; n = numel(L.t); m = L.t/60; w = L.t > 600; f = @(x) reshape(x(1:n), [], 1);
            e = 100*(f(so.log_SOC_hat) - f(so.log_SOC)); c = 100*(L.soc_hat(:, 3) - L.soc);
            pair(t.ax(1), m, e, m, c, S.blue, 'błąd SOC'); pair(t.ax(2), m, f(so.log_r_hat), m, L.r, S.blue, 'r');
            yline(t.ax(2), t.p1.Value/100, ':', 'LineWidth', 1.6, 'DisplayName', 'wartość rzeczywista');
            axis_text(1, 'Czas [min]', 'Błąd SOC [p.p.]', 'Błąd estymaty SOC', 'southeast'); axis_text(2, 'Czas [min]', 'Mnożnik rezystancji', 'Estymata rezystancji', 'southeast');
            t.ax(1).YLim = [-6 6]; t.ax(2).YLim = [min(0.8, t.p1.Value/100 - 0.1), max(1.4, t.p1.Value/100 + 0.1)]; t.ax(1).XLim = [0 m(end)]; t.ax(2).XLim = [0 m(end)];
            t.tab.Data = compare({'RMSE SOC po 10 min [p.p.]', 'Błąd SOC na końcu [p.p.]', 'Mnożnik rezystancji na końcu', 'Przesunięcie czujnika prądu na końcu [A]'}, ...
                [rms(e(w)), e(end), so.log_r_hat(n), so.log_b_hat(n)], [rms(c(w)), c(end), L.r(end), L.b(end)], 3);
        end
    end

%% Zakładka: Wyniki
    function t = tab_gallery()
        tb = uitab(tabs, 'Title', 'Wyniki');
        gl = uigridlayout(tb, [2 2], 'ColumnWidth', {320, '1x'}, 'RowHeight', {'1x', 44}, 'Padding', 12);
        F = dir(fullfile(root, 'figures', '*.png'));
        F = F(~strcmp({F.name}, 'panel.png'));
        names = erase({F.name}, '.png');
        t.list = uilistbox(gl, 'Items', cellfun(@figure_title, names, 'UniformOutput', false), 'ItemsData', names, ...
            'ValueChangedFcn', @(s, ~) show(s.Value));
        t.list.Layout.Row = [1 2];
        t.img = uiimage(gl, 'ScaleMethod', 'fit');
        t.img.Layout.Row = 1; t.img.Layout.Column = 2;
        t.cap = uilabel(gl, 'Text', '', 'FontSize', 14, 'FontWeight', 'bold', 'FontColor', S.navy, 'HorizontalAlignment', 'center');
        if ~isempty(names), show(names{1}); end
        function show(n)
            t.list.Value = n;
            t.img.ImageSource = fullfile(root, 'figures', [n '.png']);
            t.cap.Text = figure_title(n);
        end
    end

    function s = figure_title(n)
        D = {'e01_calendar_map', 'E01 Mapa starzenia kalendarzowego'
             'e01_ocv_anode', 'E01 OCV ogniwa i potencjał anody'
             'e01_plating_map', 'E01 Bezpieczny prąd bez litowania'
             'e01_resistance', 'E01 Rezystancja od temperatury i SOC'
             'e01_v_shape', 'E01 Kształt V zużycia od temperatury'
             'e02_session_0C', 'E02 Szybkie ładowanie przy 0°C'
             'e02_session_35C', 'E02 Szybkie ładowanie przy 35°C'
             'e02_summary', 'E02 Porównanie strategii ładowania'
             'e03_bode_gs', 'E03 Pętla chłodzenia: PI i GS'
             'e03_disturbance', 'E03 Odpowiedź na zakłócenie cieplne'
             'e03_lecture_session_35C', 'E03 Sesja przy 35°C: PI i GS'
             'e03_lecture_u_25C', 'E03 Sterowanie chłodzeniem przy 25°C'
             'e04_charge_temperature', 'E04 Temperatura ładowania'
             'e05_adaptive_loop', 'E05 Pętla adaptacyjna SOH'
             'e05_costs', 'E05 Energia i koszt układu termicznego'
             'e05_loss_breakdown', 'E05 Składniki utraty pojemności'
             'e05_soh_trajectories', 'E05 SOH przez 10 lat'
             'e06_monte_carlo_madryt', 'E06 Monte Carlo, Madryt'
             'e07_rls_identification', 'E07 Identyfikacja RLS'
             'e08_nasa_B0005', 'E08 Dane NASA, ogniwo B0005'
             'e09_simulink_diagram', 'E09 Schemat Simulink'
             'e09_simulink_vs_matlab_0C', 'E09 Simulink i MATLAB przy 0°C'
             'e10_robust_stability', 'E10 Stabilność odporna'
             'e11_parking_protection', 'E11 Ochrona na postoju'
             'e12_ablation', 'E12 Wkład mechanizmów'
             'e13_service_life', 'E13 Trwałość i koszt'
             'e14_sensitivity', 'E14 Wrażliwość na parametry'
             'e15_fault_tolerance', 'E15 Awaria chłodzenia'
             'e16_soh_estimation', 'E16 Pomiar SOH w BMS'
             'e17_aging_literature', 'E17 Model starzenia z literatury'
             'e18_module_uniformity', 'E18 Pakiet z modułów'
             'e19_multiscale_check', 'E19 Kontrola metody wieloskalowej'
             'e20_climate_normals', 'E20 Klimat z norm 1991-2020'
             'e21_charging_benchmark', 'E21 Porównanie z samochodami seryjnymi'
             'e22_simulink_blocks', 'E22 Bloki Simulink: sesje z dojazdem'
             'e22_simulink_bloki', 'E22 Model z bloków: schemat główny'
             'e22_simulink_pakiet', 'E22 Podsystem pakietu'
             'e22_simulink_regulator', 'E22 Podsystem regulatora GS-PI'
             'e22_simulink_starzenie', 'E22 Podsystem starzenia w sesji'
             'e22_simulink_zgodnosc', 'E22 Zgodność bloków i skryptu'
             'e23_charging_pareto', 'E23 Front Pareto szybkiego ładowania'
             'e24_regulatory', 'E24 Porównanie metod sterowania'
             'e24_simulink_bloki', 'E24 Model Simulink: stanowisko'
             'e24_simulink_lqi', 'E24 Podsystem LQI i H∞'
             'e24_simulink_mrac', 'E24 Podsystem MRAC'
             'e24_simulink_zgodnosc', 'E24 Zgodność bloków i skryptu'
             'e24_synteza', 'E24 Synteza LQI, H∞ i MRAC'
             'e25_petla_soh', 'E25 Pętla SOH: Simulink i odporność'
             'e25_simulink_bloki', 'E25 Model Simulink: 10 lat'
             'e25_simulink_pi', 'E25 Podsystem regulatora PI'
             'e25_simulink_rls', 'E25 Podsystem estymatora RLS'
             'e25_simulink_starzenie', 'E25 Podsystem starzenia'
             'e26_estymacja_soc', 'E26 Estymacja SOC w symulacji'
             'e26_nasa_soc', 'E26 Estymacja SOC, dane NASA B0005'
             'e26_simulink_bloki', 'E26 Model Simulink: estymator SOC'
             'e26_simulink_filtr', 'E26 Podsystem filtru Kalmana'
             'e26_simulink_predykcja', 'E26 Podsystem predykcji'
             'e26_simulink_wzmocnienie', 'E26 Podsystem wzmocnienia'
             'e26_simulink_zgodnosc', 'E26 Zgodność bloków i skryptu'
             'e27_mpc', 'E27 Sterowanie predykcyjne'
             'e28_limit_anody', 'E28 Odporny limit potencjału anody'
             'panel_estymacja', 'BTMS Studio: zakładka Estymacja'
             'panel_simulink', 'BTMS Studio: zakładka Simulink'
             'macierz_wymagan', 'Macierz wymagań'
             'przeglad_wynikow', 'Przegląd wyników'
             'schemat_modelu', 'Schemat modelu'
             'schemat_ukladu', 'Schemat układu sterowania'
             'schemat_sesji', 'Schemat pętli szybkiego ładowania'};
        k = find(strcmp(D(:, 1), n), 1);
        if isempty(k), s = strrep(n, '_', ' '); else, s = D{k, 2}; end
    end

%% Elementy wspólne
    function [side, main] = tab_frame(name)
        tb = uitab(tabs, 'Title', name);
        gl = uigridlayout(tb, [1 2], 'ColumnWidth', {300, '1x'}, 'Padding', [8 8 8 8]);
        side = uigridlayout(gl, [16 1], 'RowHeight', [{20, 212}, repmat({20, 26}, 1, 6), {'1x', 46}], ...
            'RowSpacing', 5, 'BackgroundColor', light);
        main = uigridlayout(gl, [2 2]);
    end
    function h = strategy_list(p, k, v)
        uilabel(p, 'Text', 'Strategie (Ctrl, aby wybrać kilka)', 'FontWeight', 'bold');
        h = uilistbox(p, 'Items', values(S.label, k), 'ItemsData', k, 'Multiselect', 'on', 'Value', v);
    end
    function e = nothing_selected(h)
        e = isempty(h.Value);
        if e, uialert(app.fig, 'Zaznacz co najmniej jedną strategię na liście.', 'Brak strategii', 'Icon', 'warning'); end
    end
    function h = numeric_field(p, tx, v, l)
        uilabel(p, 'Text', tx);
        h = uispinner(p, 'Value', v, 'Limits', l);
    end
    function h = dropdown_field(p, tx, it, d, v)
        uilabel(p, 'Text', tx);
        h = uidropdown(p, 'Items', it, 'ItemsData', d, 'Value', v);
    end
    function h = compute_button(p, f)
        h = uibutton(p, 'Text', 'Oblicz', 'FontWeight', 'bold', 'FontSize', 14, 'BackgroundColor', S.navy, ...
            'FontColor', 'w', 'ButtonPushedFcn', f);
        h.Layout.Row = 16;
    end
    function h = action_button(p, tx, f, c)
        h = uibutton(p, 'Text', tx, 'FontWeight', 'bold', 'FontSize', 13, 'BackgroundColor', c, 'FontColor', 'w', 'ButtonPushedFcn', f);
    end
    function a = four_axes(p, tt, xl)
        for k = 4:-1:1
            a(k) = uiaxes(p); a(k).Layout.Row = ceil(k/2); a(k).Layout.Column = 2 - mod(k, 2);
            title(a(k), tt{k}); xlabel(a(k), xl); hold(a(k), 'on'); grid(a(k), 'on');
        end
    end
    function h = kpi_tile(p, name)
        pn = uipanel(p, 'BackgroundColor', light, 'BorderType', 'none');
        g = uigridlayout(pn, [2 1], 'RowHeight', {16, '1x'}, 'Padding', [10 4 10 4], 'RowSpacing', 0, 'BackgroundColor', light);
        uilabel(g, 'Text', name, 'FontColor', S.grey, 'FontSize', 11);
        h = uilabel(g, 'Text', '-', 'FontSize', 20, 'FontWeight', 'bold', 'FontColor', S.navy);
    end
    function set_kpi(h, txt, ok)
        h.Text = txt;
        if ok, h.FontColor = S.green; else, h.FontColor = S.red; end
    end
    function plot_strategy(a, x, y, k)
        plot(a, x, y, 'Color', S.col(k), 'LineWidth', 1.8, 'DisplayName', S.short(k));
    end
    function clear_axes(h)
        arrayfun(@(a) cla(a), h);
        % cla pomija linie z HandleVisibility 'off', dlatego dodatkowo usuwanie po typie
        for ty = {'line', 'constantline', 'patch', 'stair'}, delete(findall(h, 'Type', ty{1})); end
    end
    function limit_line(a, y)
        yline(a, y, '--', 'Color', S.red, 'HandleVisibility', 'off');
    end
    function D = format_table(D)
        D(:, 2:end) = cellfun(@(x) num_pl(x, 1), D(:, 2:end), 'UniformOutput', false);
    end
    function center_table(h)
        addStyle(h, uistyle('HorizontalAlignment', 'center'), 'column', 2:numel(h.ColumnName));
    end
    function close_app(~, ~)
        if ~isempty(app.timer) && isvalid(app.timer), stop(app.timer); delete(app.timer); end
        delete(app.fig);
    end
end

%% Cyfrowy bliźniak: rysunek pakietu z przepływami ciepła
function H = twin_init(a)
axis(a, 'off'); hold(a, 'on'); a.XLim = [0 10]; a.YLim = [0 10]; a.DataAspectRatioMode = 'manual';
a.DataAspectRatio = [1 1 1]; a.Toolbar.Visible = 'off'; disableDefaultInteractivity(a);
H.amb = text(a, 5, 9.6, '', 'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold');
H.surf = rectangle(a, 'Position', [0.6 3.4 6.4 5.2], 'Curvature', 0.08, 'LineWidth', 1.5);
H.core = rectangle(a, 'Position', [1.9 4.6 3.8 2.8], 'Curvature', 0.1, 'LineWidth', 1.5);
H.tcore = text(a, 3.8, 6.4, '', 'HorizontalAlignment', 'center', 'FontSize', 15, 'FontWeight', 'bold');
H.tgen = text(a, 3.8, 5.3, '', 'HorizontalAlignment', 'center', 'FontSize', 11);
H.tsurf = text(a, 3.8, 3.9, '', 'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold');
H.pipe = rectangle(a, 'Position', [0.6 1.6 6.4 1.0], 'Curvature', 0.4, 'LineWidth', 1.2);
H.tpipe = text(a, 3.8, 2.1, '', 'HorizontalAlignment', 'center', 'FontSize', 11, 'FontWeight', 'bold');
H.mode = text(a, 3.8, 0.8, '', 'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold');
rectangle(a, 'Position', [7.9 3.4 1.2 5.2], 'LineWidth', 1.5);
H.socbar = rectangle(a, 'Position', [7.9 3.4 1.2 0.01], 'FaceColor', [0.17 0.5 0.42], 'EdgeColor', 'none');
H.tsoc = text(a, 8.5, 2.9, '', 'HorizontalAlignment', 'center', 'FontSize', 12, 'FontWeight', 'bold');
H.tI = text(a, 8.5, 1.9, '', 'HorizontalAlignment', 'center', 'FontSize', 11);
H.tphi = text(a, 8.5, 1.0, '', 'HorizontalAlignment', 'center', 'FontSize', 11, 'FontWeight', 'bold');
H.tmod = text(a, 3.8, 8.1, '', 'HorizontalAlignment', 'center', 'FontSize', 10);
end

function twin_update(H, L, k, Ta, P)
c = @(T) temp_color(T);
H.amb.String = sprintf('Otoczenie %s °C', num_pl(Ta, 1));
H.core.FaceColor = c(L.Tc(k)); H.surf.FaceColor = c(L.Ts(k));
H.tcore.String = sprintf('rdzeń %s °C', num_pl(L.Tc(k), 1));
H.tgen.String = sprintf('ciepło %s kW', num_pl(L.Qgen(k)/1000, 2));
H.tsurf.String = sprintf('powierzchnia %s °C', num_pl(L.Ts(k), 1));
u = L.u(k);
if u > 0.005
    H.pipe.FaceColor = [0.55 0.78 0.95];
    H.tpipe.String = sprintf('ciecz %d °C, chłodzenie %s kW', P.T_chill, num_pl(L.Qact(k)/1000, 2));
    H.mode.String = sprintf('CHŁODZENIE u = %s', num_pl(u, 2)); H.mode.Color = [0 0.4 0.75];
elseif u < -0.005
    H.pipe.FaceColor = [0.98 0.72 0.5];
    H.tpipe.String = sprintf('grzałka %s kW', num_pl(-L.Qact(k)/1000, 2));
    H.mode.String = sprintf('GRZANIE u = %s', num_pl(u, 2)); H.mode.Color = [0.85 0.45 0.15];
else
    H.pipe.FaceColor = [0.9 0.9 0.9]; H.tpipe.String = 'układ termiczny wyłączony';
    H.mode.String = 'BEZ STEROWANIA'; H.mode.Color = [0.45 0.5 0.56];
end
s = min(max(L.soc(k), 0), 1);
H.socbar.Position = [7.9 3.4 1.2 max(5.2*s, 0.01)];
H.tsoc.String = sprintf('SOC %s%%', num_pl(100*s, 0));
H.tI.String = sprintf('%s A', num_pl(L.I(k), 0));
H.tphi.String = sprintf('φ_{an} %s mV', num_pl(1000*L.phi(k), 0));
if L.phi(k) < 0, H.tphi.Color = [0.75 0.18 0.16]; else, H.tphi.Color = [0.17 0.5 0.42]; end
if L.Tc_hot(k) - L.Tc_cold(k) > 0.01
    H.tmod.String = sprintf('moduły: najcieplejszy %s °C, najzimniejszy %s °C', num_pl(L.Tc_hot(k), 1), num_pl(L.Tc_cold(k), 1));
else
    H.tmod.String = '';
end
end

function c = temp_color(T)
x = [-20 0 15 25 32 40 50];
C = [0.20 0.30 0.80; 0.35 0.65 0.95; 0.55 0.85 0.75; 0.80 0.92 0.55; 1.00 0.85 0.40; 0.95 0.50 0.30; 0.80 0.15 0.15];
T = min(max(T, x(1)), x(end));
c = interp1(x, C, T);
end
