function app = panel()
%PANEL  Interaktywny panel: sesja ładowania, doba i wieloletnia eksploatacja.
bms_setup();
P = bms_params();
S = plot_style();
keys = {'CC','PI','GS','GS_SAFE','STD_100','STD_90','LIFE','LIFE_ADAPT','LIFE_PRO'};
long = keys(5:9);
clim = {'opole','madryt','dubaj'};

app.fig = uifigure('Name', 'Sterowanie ładowaniem i temperaturą baterii', 'Position', [60 60 1280 760]);
try theme(app.fig, 'light'); catch, end
g = uigridlayout(app.fig, [1 1], 'Padding', 0);
tabs = uitabgroup(g);
app.session = tab_session();
app.day = tab_day();
app.life = tab_life();

    function t = tab_session()
        [side, main] = tab_frame('Szybkie ładowanie', [3 2]);
        t.list = strategy_list(side, keys, {'STD_90', 'LIFE'});
        t.Ta = numeric_field(side, 'Temperatura otoczenia [°C]', 0, [-10 45]);
        t.s0 = numeric_field(side, 'SOC na początku [%]', 20, [5 70]);
        t.s1 = numeric_field(side, 'SOC docelowy [%]', 80, [30 100]);
        t.ax = result_axes(main, {'Prąd [A]', 'Temperatura rdzenia [°C]', 'Potencjał anody [mV]', 'SOC [%]'}, 'Czas od podłączenia [min]');
        t.tab = uitable(main, 'ColumnName', {'Strategia', 'Czas [min]', 'Tc,max [°C]', 'φ min [mV]', 'Litowanie [ppm]', 'Energia BTMS [kWh]'});
        t.tab.Layout.Column = [1 2];
        t.button = compute_button(side, @simulate_tab);
        simulate_tab();
        function simulate_tab(~, ~)
            arrayfun(@(a) cla(a), t.ax); D = {};
            o = struct('Ta', t.Ta.Value, 'soc_plug', t.s0.Value/100, 'soc_target', max(t.s1.Value, t.s0.Value + 5)/100);
            for s = t.list.Value
                [r, L] = simulate_session(P, strategy_config(P, s{1}), o);
                plot_strategy(t.ax(1), L.t/60, L.I, s{1}); plot_strategy(t.ax(2), L.t/60, L.Tc, s{1});
                plot_strategy(t.ax(3), L.t/60, 1000*L.phi, s{1}); plot_strategy(t.ax(4), L.t/60, 100*L.soc, s{1});
                D(end+1, :) = {S.short(s{1}), r.t_charge_min, r.Tc_max, r.phi_min_mV, r.Q_pl_ppm, r.E_TM_kWh}; %#ok<AGROW>
            end
            limit_line(t.ax(2), 40); limit_line(t.ax(3), 0); legend(t.ax(1), 'Location', 'best');
            t.tab.Data = format_table(D);
        end
    end

    function t = tab_day()
        [side, main] = tab_frame('Doba', [2 2]);
        t.list = strategy_list(side, long, {'STD_100', 'LIFE_ADAPT', 'LIFE_PRO'});
        t.cl = dropdown_field(side, 'Klimat', {'Opole', 'Madryt', 'Dubaj'}, clim, 'dubaj');
        t.m = numeric_field(side, 'Miesiąc', 7, [1 12]);
        t.trip = dropdown_field(side, 'Rodzaj dnia', {'roboczy', 'trasa z ładowaniem DC'}, {false, true}, false);
        t.ax = result_axes(main, {'Temperatura rdzenia [°C]', 'SOC [%]', 'Prąd pakietu [A]', 'Sterowanie termiczne u'}, 'Godzina');
        t.button = compute_button(side, @simulate_tab);
        simulate_tab();
        function simulate_tab(~, ~)
            arrayfun(@(a) cla(a), t.ax);
            C = climate_profile(t.cl.Value); doy = (round(t.m.Value) - 0.5)*365/12;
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

    function t = tab_life()
        [side, main] = tab_frame('Eksploatacja', [3 2]);
        t.list = strategy_list(side, long, {'STD_100', 'LIFE_PRO'});
        t.cl = dropdown_field(side, 'Klimat', {'Opole', 'Madryt', 'Dubaj'}, clim, 'dubaj');
        t.km = numeric_field(side, 'Przebieg dzienny [km]', P.km_per_day, [10 120]);
        t.dc = numeric_field(side, 'Szybkie ładowania w miesiącu', P.dc_per_month, [0 10]);
        t.y = numeric_field(side, 'Horyzont [lata]', 10, [1 20]);
        t.ax = result_axes(main, {'SOH [%]', 'Docelowy SOC [%]', 'Maksymalna Tc w pracy [°C]', 'Energia BTMS [kWh/mies.]'}, 'Lata');
        t.tab = uitable(main, 'ColumnName', {'Strategia', 'SOH [%]', 'Kalendarzowe [%]', 'Cykliczne [%]', 'Litowanie [%]', 'Energia [kWh/rok]'});
        t.tab.Layout.Column = [1 2];
        t.button = compute_button(side, @simulate_tab);
        function simulate_tab(~, ~)
            arrayfun(@(a) cla(a), t.ax); D = {};
            Q = P; Q.km_per_day = t.km.Value; Q.dc_per_month = round(t.dc.Value);
            w = uiprogressdlg(app.fig, 'Title', 'Symulacja', 'Indeterminate', 'on');
            for s = t.list.Value
                w.Message = S.short(s{1});
                [M, i] = simulate_lifetime(Q, s{1}, t.cl.Value, struct('years', round(t.y.Value)));
                plot_strategy(t.ax(1), [0; M.t_years], 100*[1; M.SOH], s{1}); plot_strategy(t.ax(2), M.t_years, 100*M.soc_ac, s{1});
                plot_strategy(t.ax(3), M.t_years, M.Tc_max_active, s{1}); plot_strategy(t.ax(4), M.t_years, M.E_TM_kWh, s{1});
                D(end+1, :) = {S.short(s{1}), 100*i.SOH_10y, 100*i.Q_cal, 100*i.Q_cyc, 100*i.Q_pl, i.E_TM_kWh_year}; %#ok<AGROW>
            end
            close(w);
            limit_line(t.ax(1), 80); limit_line(t.ax(3), 40); legend(t.ax(1), 'Location', 'best');
            t.tab.Data = format_table(D);
        end
    end

    function [side, main] = tab_frame(name, sz)
        tb = uitab(tabs, 'Title', name);
        gl = uigridlayout(tb, [1 2], 'ColumnWidth', {250, '1x'});
        side = uigridlayout(gl, [14 1], 'RowHeight', [{20, 170}, repmat({20, 26}, 1, 5), {14, 36}], 'RowSpacing', 5);
        main = uigridlayout(gl, sz);
        if sz(1) == 3, main.RowHeight = {'1x', '1x', 150}; end
    end
    function h = strategy_list(p, k, v)
        uilabel(p, 'Text', 'Strategie (Ctrl, aby wybrać kilka)', 'FontWeight', 'bold');
        h = uilistbox(p, 'Items', values(S.short, k), 'ItemsData', k, 'Multiselect', 'on', 'Value', v);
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
        h = uibutton(p, 'Text', 'Oblicz', 'FontWeight', 'bold', 'BackgroundColor', S.navy, 'FontColor', 'w', 'ButtonPushedFcn', f);
        h.Layout.Row = 14;
    end
    function a = result_axes(p, tt, xl)
        for k = 4:-1:1
            a(k) = uiaxes(p); a(k).Layout.Row = ceil(k/2); a(k).Layout.Column = 2 - mod(k, 2);
            title(a(k), tt{k}); xlabel(a(k), xl); hold(a(k), 'on'); grid(a(k), 'on');
        end
    end
    function plot_strategy(a, x, y, k)
        plot(a, x, y, 'Color', S.col(k), 'LineWidth', 1.8, 'DisplayName', S.short(k));
    end
    function limit_line(a, y)
        yline(a, y, '--', 'Color', S.red, 'HandleVisibility', 'off');
    end
    function D = format_table(D)
        D(:, 2:end) = cellfun(@(x) num_pl(x, 1), D(:, 2:end), 'UniformOutput', false);
    end
end
