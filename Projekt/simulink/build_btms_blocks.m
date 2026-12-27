function model = build_btms_blocks(model)
%BUILD_BTMS_BLOCKS  Model Simulink sesji szybkiego ładowania zbudowany ze standardowych bloków.
%
%   build_btms_blocks() zapisuje model simulink/btms_bloki.slx.
%
%   Model nie zawiera bloków MATLAB Function. Każde równanie jest złożone
%   z bloków Integrator, Gain, Sum, Product, MinMax, Saturation, Switch,
%   Lookup Table, Math Function, Memory i bloków logicznych. Stan obiektu
%   całkują bloki Integrator (czas ciągły, solver ode45). Podsystemy z maskami:
%     Regulator prądu ładowania   minimum limitów: ładowarka, profil SOC,
%                                 nadzór termiczny, tablica BMS, anoda, CV
%     Tryb pracy                  dojazd autostradą, potem ładowanie DC
%     Regulator temperatury GS-PI harmonogram k(rho), PI z anti-windupem
%                                 i resetem przy podłączeniu, sprzężenie
%                                 w przód od strat, podgrzewanie
%     Pakiet 96s50p               model elektryczny 1RC, potencjał anody,
%                                 układ chłodzenia i grzania, model cieplny
%                                 z dwoma węzłami
%     Obserwator Tc               estymata temperatury rdzenia z pomiaru Ts
%     Wskaźniki                   energia układu termicznego i litowanie
%     Starzenie w sesji           czas i liczba cykli zastępczych, utrata
%                                 pojemności względem stanu po 3 latach
%     Monitor wymagań             Tc,max i phi_min ładowania, czas
%                                 przekroczeń, flaga spełnienia wymagania 4
%   Wyniki sesji pokazują bloki Display na schemacie.
%   Parametry: btms_blocks_params (zmienne P i sb w przestrzeni roboczej).

if nargin < 1, model = 'btms_bloki'; end
here = fileparts(mfilename('fullpath'));
load_system('simulink');
if bdIsLoaded(model), close_system(model, 0); end
f = fullfile(here, [model '.slx']);
if exist(f, 'file'), delete(f); end
new_system(model);
set_param(model, 'Solver', 'ode45', 'StopTime', 'sb.t_stop', 'MaxStep', '1', 'RelTol', '1e-6', ...
    'SaveOutput', 'off', 'SaveTime', 'off', 'SignalLogging', 'off', 'ReturnWorkspaceOutputs', 'on');
set_param(model, 'InitFcn', sprintf(['if ~(exist(''P'', ''var'') && exist(''sb'', ''var''))\n' ...
    '    addpath(fileparts(get_param(bdroot, ''FileName'')));\n    btms_blocks_params(0, ''LIFE'');\nend']));

%% Podsystemy
cur = new_sub(model, 'Regulator prądu ładowania', [220 60 390 200], {'SOC', 'Tc_hat', 'V1'}, {'I_ład'});
build_current(cur);
md = new_sub(model, 'Tryb pracy', [530 70 620 210], {'I_ład', 'SOC', 'P_aux'}, {'I_pack', 'ładowanie'});
build_mode(md);
tc = new_sub(model, 'Regulator temperatury GS-PI', [220 320 390 470], {'Tc_hat', 'Ts', 'Qgen_hat', 'ładowanie'}, {'u'});
build_thermal_controller(tc);
pk = new_sub(model, 'Pakiet 96s50p', [700 60 880 460], {'I_pack', 'u', 'Ta'}, ...
    {'Tc', 'Ts', 'SOC', 'V1', 'V_cell', 'Qgen', 'phi_an', 'f_pl', 'Q_act', 'P_aux', 'I_cell'});
build_pack(pk);
ob = new_sub(model, 'Obserwator Tc', [220 560 390 660], {'Ts', 'I_pack', 'SOC'}, {'Tc_hat', 'Qgen_hat'});
build_observer(ob);
wk = new_sub(model, 'Wskaźniki', [1060 560 1210 660], {'P_aux', 'f_pl', 'I_cell'}, {'E_TM_kWh', 'Q_pl_ppm'});
build_metrics(wk);
ag = new_sub(model, 'Starzenie w sesji', [1060 710 1210 830], {'Tc', 'SOC', 'I_cell', 'Q_pl_ppm'}, ...
    {'dQ_ppm', 'Q_cal_ppm', 'Q_cyc_ppm'});
build_aging(ag);
mn = new_sub(model, 'Monitor wymagań', [1060 880 1210 1010], {'Tc', 'phi_an', 'ładowanie'}, ...
    {'Tc_max', 'phi_min_mV', 't_Tc40_s', 't_phi0_s', 'spełnione'});
build_monitor(mn);

mask(cur, 'Regulator prądu ładowania', ['I = min(I_ładowarki, I_profil(SOC), I_term(Tc), I_tablica(Tc), I_anoda, I_CV). ' ...
    'I_anoda = np (U_an(SOC) - phi_margin)/R_an(Tc), I_CV = np (Vmax - OCV - V1)/R0.'], 'Regulator\nprądu\nładowania', [0.86 0.93 1.0]);
mask(md, 'Tryb pracy', ['Do chwili t_dojazdu jazda autostradą: I = -(P_jazdy + P_aux)/(ns OCV). ' ...
    'Potem ładowanie DC prądem z regulatora. Wyjście ładowanie = 1 po podłączeniu.'], 'Tryb\npracy\njazda,\nładowanie', [1.0 0.97 0.80]);
mask(tc, 'Regulator temperatury GS-PI', ['rho = Ts - Tchill, k = 17/rho w granicach od 1 do 3, Kp = 0,0725 k, Ki = 47,5e-6 k. ' ...
    'u = sat(Kp e + z + FF), całkowanie wstrzymane przy nasyceniu, grzanie u = -min(1, Kh (T_heat - Tc)). ' ...
    'Tref: w jeździe Tref_drive, w ładowaniu Tref_charge, integrator zerowany przy podłączeniu.'], ...
    'Regulator\ntemperatury\nGS-PI', [0.88 0.96 0.90]);
mask(pk, 'Pakiet 96s50p', ['Model elektryczny 1RC, potencjał anody, chłodzenie i grzanie, model cieplny z dwoma węzłami: ' ...
    'Cc dTc/dt = Qgen - Gcs (Tc - Ts), Cs dTs/dt = Gcs (Tc - Ts) - Gamb (Ts - Ta) - Qact.'], 'Pakiet\n96s50p\n60,5 kWh', [1.0 0.93 0.85]);
mask(ob, 'Obserwator Tc', 'Cc dTc_hat/dt = Qgen_hat - Gcs (Tc_hat - Ts), błąd zanika ze stałą Cc/Gcs = 95 s.', ...
    'Obserwator\nTc', [0.93 0.90 1.0]);
mask(wk, 'Wskaźniki', 'Energia układu termicznego [kWh] i trwała utrata pojemności przez litowanie [ppm].', ...
    'Wskaźniki', [0.95 0.95 0.95]);
mask(ag, 'Starzenie w sesji', ['dt_eq/dt = f_cal(T) f_cal(SOC)/86400, dFEC_eq/dt = |I|/(2 Q 3600) f_cyc(T) f_C(C) f_S(SOC). ' ...
    'Q_cal = k_cal t_eq^0,75, Q_cyc = k_cyc FEC_eq^0,5, przyrost względem stanu po 3 latach.'], ...
    'Starzenie\nw sesji', [0.98 0.90 0.90]);
mask(mn, 'Monitor wymagań', ['Tc,max i phi_min w czasie ładowania, czas z Tc > 40°C i z phi_an < 0. ' ...
    'spełnione = 1, gdy oba czasy są zerowe (wymaganie 4: nominalne temperatury, brak litowania).'], ...
    'Monitor\nwymagań', [0.90 0.97 0.97]);

%% Źródła, zatrzymanie, zapis
add_block('simulink/Sources/Constant', [model '/Ta'], 'Value', 'sb.Ta', 'Position', [600 400 650 430]);
B(model, 'Logic and Bit Operations/Compare To Constant', 'SOC osiągnął cel', [1085 120 1150 150], ...
    'relop', '>=', 'const', 'sb.soc_target - 1e-4');
B(model, 'Logic and Bit Operations/Compare To Constant', 'po podłączeniu', [1130 165 1190 195], 'relop', '>', 'const', '0.5');
B(model, 'Logic and Bit Operations/Logical Operator', 'koniec ładowania', [1220 120 1250 200], 'Operator', 'AND');
B(model, 'Sinks/Stop Simulation', 'Stop', [1280 145 1310 175]);
B(model, 'Signal Routing/Mux', 'Mux T', [1140 20 1145 90], 'Inputs', '3');
B(model, 'Sinks/Scope', 'Temperatury', [1190 40 1220 70]);
B(model, 'Sinks/Scope', 'Prąd i potencjał anody', [1190 230 1220 290], 'NumInputPorts', '2');
logs = {'log_Tc', 'log_Ts', 'log_SOC', 'log_V', 'log_I', 'log_u', 'log_phi', 'log_Tc_hat', 'log_E', 'log_Qpl', 'log_dQ', 'log_mode'};
tags = {'Tc', 'Ts', 'SOC', 'V', 'I', 'u', 'phi', 'Tc_hat', 'E', 'Qpl', 'dQ', 'mode'};
for k = 1:numel(logs)
    y = 20 + 50*(k-1);
    add_block('simulink/Signal Routing/From', [model '/From ' tags{k}], 'GotoTag', tags{k}, 'Position', [1720 y 1770 y+25]);
    add_block('simulink/Sinks/To Workspace', [model '/' logs{k}], 'VariableName', logs{k}, ...
        'SaveFormat', 'Array', 'Position', [1810 y 1880 y+25]);
end
add_block('simulink/Sinks/To Workspace', [model '/log_t'], 'VariableName', 'log_t', 'SaveFormat', 'Array', ...
    'Position', [1810 620 1880 645]);
B(model, 'Sources/Clock', 'Czas', [1730 620 1760 645]);
% Wyniki sesji na schemacie
B(model, 'Math Operations/Bias', '- t_dojazdu', [1290 1060 1340 1090], 'Bias', '-sb.drive_s');
B(model, 'Math Operations/Gain', 's na min', [1370 1060 1420 1090], 'Gain', '1/60');
B(model, 'Discontinuities/Saturation', '≥ 0', [1450 1060 1490 1090], 'UpperLimit', 'inf', 'LowerLimit', '0');
B(model, 'Sources/Clock', 'Czas sesji', [1230 1060 1260 1090]);
disp_names = {'Czas ładowania [min]', 'Tc,max ładowania [°C]', 'φ_min ładowania [mV]', 'Energia układu termicznego [kWh]', ...
    'Litowanie [ppm]', 'Utrata pojemności w sesji [ppm]', 'Wymaganie 4 (1 = spełnione)'};
dpos = [1540 1060; 1290 878; 1290 930; 1290 570; 1290 620; 1290 715; 1290 982];
for k = 1:numel(disp_names)
    B(model, 'Sinks/Display', disp_names{k}, [dpos(k, :) dpos(k, :) + [130 30]], 'Format', 'short');
end

%% Połączenia
% Główna pętla sterowania liniami, pozostałe sygnały przez etykiety Goto i From
W = @(a, b) add_line(model, a, b, 'autorouting', 'smart');
W('Regulator prądu ładowania/1', 'Tryb pracy/1');
W('Tryb pracy/1', 'Pakiet 96s50p/1');
W('Regulator temperatury GS-PI/1', 'Pakiet 96s50p/2');
W('Ta/1', 'Pakiet 96s50p/3');
tag_in(model, 'Regulator prądu ładowania', {'SOC', 'Tc_hat', 'V1'});
tag_in(model, 'Tryb pracy', {'', 'SOC', 'P_aux'});
tag_in(model, 'Regulator temperatury GS-PI', {'Tc_hat', 'Ts', 'Qgen_hat', 'mode'});
tag_in(model, 'Obserwator Tc', {'Ts', 'I', 'SOC'});
tag_in(model, 'Wskaźniki', {'P_aux', 'f_pl', 'I_cell'});
tag_in(model, 'Starzenie w sesji', {'Tc', 'SOC', 'I_cell', 'Qpl'});
tag_in(model, 'Monitor wymagań', {'Tc', 'phi', 'mode'});
tag_in(model, 'SOC osiągnął cel', {'SOC'});
tag_in(model, 'po podłączeniu', {'mode'});
tag_in(model, 'Mux T', {'Tc', 'Ts', 'Tc_hat'});
tag_in(model, 'Prąd i potencjał anody', {'I', 'phi'});
tag_out(model, 'Pakiet 96s50p', {'Tc', 'Ts', 'SOC', 'V1', 'V', '', 'phi', 'f_pl', '', 'P_aux', 'I_cell'});
tag_out(model, 'Obserwator Tc', {'Tc_hat', 'Qgen_hat'});
tag_out(model, 'Starzenie w sesji', {'-', '', ''});
tag_out(model, 'Monitor wymagań', {'-', '-', '', '', '-'});
% Sygnały z linią do dalszego bloku i odgałęzieniem do etykiety
src = {'Tryb pracy/1', 'I', [640 30 690 46]; 'Tryb pracy/2', 'mode', [640 220 690 236]; ...
       'Regulator temperatury GS-PI/1', 'u', [440 480 490 496]; 'Wskaźniki/1', 'E', [1235 540 1285 556]; ...
       'Wskaźniki/2', 'Qpl', [1235 657 1285 673]; 'Starzenie w sesji/1', 'dQ', [1235 692 1285 708]};
W('SOC osiągnął cel/1', 'koniec ładowania/1'); W('po podłączeniu/1', 'koniec ładowania/2');
W('koniec ładowania/1', 'Stop/1');
W('Mux T/1', 'Temperatury/1');
W('Czas sesji/1', '- t_dojazdu/1'); W('- t_dojazdu/1', 's na min/1'); W('s na min/1', '≥ 0/1');
W('≥ 0/1', 'Czas ładowania [min]/1');
W('Monitor wymagań/1', 'Tc,max ładowania [°C]/1');
W('Monitor wymagań/2', 'φ_min ładowania [mV]/1');
W('Monitor wymagań/5', 'Wymaganie 4 (1 = spełnione)/1');
W('Wskaźniki/1', 'Energia układu termicznego [kWh]/1');
W('Wskaźniki/2', 'Litowanie [ppm]/1');
W('Starzenie w sesji/1', 'Utrata pojemności w sesji [ppm]/1');
for k = 1:size(src, 1)
    add_block('simulink/Signal Routing/Goto', [model '/Goto ' src{k, 2}], 'GotoTag', src{k, 2}, ...
        'Position', src{k, 3}, 'ShowName', 'off');
    W(src{k, 1}, ['Goto ' src{k, 2} '/1']);
end
for k = 1:numel(logs)
    W(['From ' tags{k} '/1'], [logs{k} '/1']);
end
W('Czas/1', 'log_t/1');

note(model, ['Sesja szybkiego ładowania: dojazd autostradą z podgrzewaniem, potem ładowanie od 20 do 80% SOC.' newline ...
    'Model ze standardowych bloków Simulinka, bez bloków MATLAB Function.' newline ...
    'Parametry: btms_blocks_params(Ta, strategia, SOH, t_dojazdu). Porównanie ze skryptem MATLAB: run_simulink_blocks' newline ...
    'Karol Fabianek, Paweł Fortuna. Sterowanie adaptacyjne i odporne, Politechnika Opolska'], [40 1060 900 1130]);
save_system(model, f);
close_system(model, 0);
fprintf('   model Simulink z bloków zapisany: %s\n', f);
end

%% Tryb pracy: dojazd, potem ładowanie
function build_mode(s)
B(s, 'Sources/Clock', 'czas', [40 300 70 330]);
B(s, 'Logic and Bit Operations/Compare To Constant', 't ≥ t_dojazdu', [110 300 180 330], 'relop', '>=', 'const', 'sb.drive_s');
B(s, 'Signal Attributes/Data Type Conversion', 'na double', [220 300 270 330], 'OutDataTypeStr', 'double');
B(s, 'Continuous/Transfer Fcn', 'P_aux z poprzedniej sekundy', [120 200 200 240], 'Numerator', '1', 'Denominator', '[1 1]');
B(s, 'Sources/Constant', 'P_jazdy', [120 140 180 170], 'Value', 'sb.P_drive');
B(s, 'Math Operations/Sum', 'P_jazdy + P_aux', [240 150 270 230], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Lookup Tables/1-D Lookup Table', 'OCV(SOC)', [120 80 180 120], 'BreakpointsForDimension1', 'sb.soc_bp', ...
    'Table', 'sb.ocv', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Gain', 'ns', [220 85 260 115], 'Gain', 'P.ns');
B(s, 'Math Operations/Product', 'P:(ns OCV)', [320 100 350 200], 'Inputs', '*/');
B(s, 'Math Operations/Gain', 'I jazdy = -P:U', [390 135 440 165], 'Gain', '-1');
B(s, 'Signal Routing/Switch', 'jazda albo ładowanie', [500 40 540 180], 'Criteria', 'u2 ~= 0');
set_param([s '/I_ład'], 'Position', [30 48 60 62]);
set_param([s '/SOC'], 'Position', [30 93 60 107]);
set_param([s '/P_aux'], 'Position', [30 213 60 227]);
set_param([s '/I_pack'], 'Position', [600 103 630 117]);
set_param([s '/ładowanie'], 'Position', [600 308 630 322]);
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('czas/1', 't ≥ t_dojazdu/1'); W('t ≥ t_dojazdu/1', 'na double/1');
W('P_aux/1', 'P_aux z poprzedniej sekundy/1');
W('P_jazdy/1', 'P_jazdy + P_aux/1'); W('P_aux z poprzedniej sekundy/1', 'P_jazdy + P_aux/2');
W('SOC/1', 'OCV(SOC)/1'); W('OCV(SOC)/1', 'ns/1');
W('P_jazdy + P_aux/1', 'P:(ns OCV)/1'); W('ns/1', 'P:(ns OCV)/2'); W('P:(ns OCV)/1', 'I jazdy = -P:U/1');
W('I_ład/1', 'jazda albo ładowanie/1'); W('t ≥ t_dojazdu/1', 'jazda albo ładowanie/2'); W('I jazdy = -P:U/1', 'jazda albo ładowanie/3');
W('jazda albo ładowanie/1', 'I_pack/1'); W('na double/1', 'ładowanie/1');
end

%% Regulator prądu ładowania
function build_current(s)
B(s, 'Sources/Constant', 'I ładowarki', [200 20 260 50], 'Value', 'sb.I_cap');
B(s, 'Lookup Tables/1-D Lookup Table', 'Profil SOC', [200 80 260 120], 'BreakpointsForDimension1', 'sb.soc_bp', ...
    'Table', 'sb.I_prof', 'ExtrapMethod', 'Clip');
B(s, 'Lookup Tables/1-D Lookup Table', 'Nadzór termiczny', [200 150 260 190], 'BreakpointsForDimension1', 'sb.T_bp', ...
    'Table', 'sb.I_term', 'ExtrapMethod', 'Clip');
B(s, 'Lookup Tables/1-D Lookup Table', 'Tablica BMS', [200 220 260 260], 'BreakpointsForDimension1', 'sb.T_bp', ...
    'Table', 'sb.I_std', 'ExtrapMethod', 'Clip');
% Limit z potencjału anody
add_resistance(s, 'Rezystancje', [180 300 280 400]);
B(s, 'Lookup Tables/1-D Lookup Table', 'U_an(SOC)', [200 430 260 470], 'BreakpointsForDimension1', 'sb.soc_bp', ...
    'Table', 'sb.Uan', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Bias', 'minus zapas 15 mV', [300 435 360 465], 'Bias', '-P.phi_margin');
B(s, 'Math Operations/Product', 'np·φ:R_an', [400 380 440 470], 'Inputs', '*/');
B(s, 'Math Operations/Gain', 'np', [470 410 510 440], 'Gain', 'P.np');
B(s, 'Sources/Constant', 'bez limitu anody', [470 470 530 500], 'Value', '1e4');
B(s, 'Sources/Constant', 'limit anody włączony', [470 520 530 550], 'Value', 'sb.plating');
B(s, 'Signal Routing/Switch', 'I anoda', [560 420 600 500], 'Criteria', 'u2 ~= 0');
% Faza stałego napięcia
B(s, 'Lookup Tables/1-D Lookup Table', 'OCV(SOC)', [200 560 260 600], 'BreakpointsForDimension1', 'sb.soc_bp', ...
    'Table', 'sb.ocv', 'ExtrapMethod', 'Clip');
B(s, 'Sources/Constant', 'Vmax', [200 620 260 650], 'Value', 'sb.Vmax');
B(s, 'Math Operations/Sum', 'Vmax - OCV - V1', [320 570 350 660], 'Inputs', '-+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Product', 'ΔV:R0', [400 570 440 660], 'Inputs', '*/');
B(s, 'Math Operations/Gain', 'np CV', [470 600 510 630], 'Gain', 'P.np');
B(s, 'Math Operations/MinMax', 'min', [680 40 720 560], 'Function', 'min', 'Inputs', '6');
B(s, 'Discontinuities/Saturation', 'I ≥ 0', [760 280 800 320], 'UpperLimit', 'inf', 'LowerLimit', '0');
set_param([s '/SOC'], 'Position', [30 90 60 104]);
set_param([s '/Tc_hat'], 'Position', [30 190 60 204]);
set_param([s '/V1'], 'Position', [30 640 60 654]);
set_param([s '/I_ład'], 'Position', [850 293 880 307]);
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('SOC/1', 'Profil SOC/1'); W('Tc_hat/1', 'Nadzór termiczny/1'); W('Tc_hat/1', 'Tablica BMS/1');
W('Tc_hat/1', 'Rezystancje/1'); W('SOC/1', 'Rezystancje/2');
W('SOC/1', 'U_an(SOC)/1'); W('U_an(SOC)/1', 'minus zapas 15 mV/1');
W('minus zapas 15 mV/1', 'np·φ:R_an/1'); W('Rezystancje/3', 'np·φ:R_an/2');
W('np·φ:R_an/1', 'np/1'); W('np/1', 'I anoda/1'); W('limit anody włączony/1', 'I anoda/2'); W('bez limitu anody/1', 'I anoda/3');
W('SOC/1', 'OCV(SOC)/1'); W('OCV(SOC)/1', 'Vmax - OCV - V1/1'); W('Vmax/1', 'Vmax - OCV - V1/2'); W('V1/1', 'Vmax - OCV - V1/3');
W('Vmax - OCV - V1/1', 'ΔV:R0/1'); W('Rezystancje/1', 'ΔV:R0/2'); W('ΔV:R0/1', 'np CV/1');
W('I ładowarki/1', 'min/1'); W('Profil SOC/1', 'min/2'); W('Nadzór termiczny/1', 'min/3');
W('Tablica BMS/1', 'min/4'); W('I anoda/1', 'min/5'); W('np CV/1', 'min/6');
W('min/1', 'I ≥ 0/1'); W('I ≥ 0/1', 'I_ład/1');
end

%% Regulator temperatury GS-PI
function build_thermal_controller(s)
B(s, 'Math Operations/Bias', 'rho = Ts - Tchill', [120 160 190 190], 'Bias', '-P.T_chill');
B(s, 'Lookup Tables/1-D Lookup Table', 'Harmonogram k(rho)', [230 150 300 200], 'BreakpointsForDimension1', 'sb.rho_bp', ...
    'Table', 'sb.k_tab', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Gain', 'Kp0', [340 130 390 160], 'Gain', 'P.Kp');
B(s, 'Math Operations/Gain', 'Ki0', [340 190 390 220], 'Gain', 'P.Ki');
B(s, 'Sources/Constant', 'Tref ładowania', [40 -60 100 -30], 'Value', 'sb.Tref');
B(s, 'Sources/Constant', 'Tref jazdy', [40 10 100 40], 'Value', 'sb.Tref_drive');
B(s, 'Signal Routing/Switch', 'Tref', [140 -60 180 40], 'Criteria', 'u2 ~= 0');
B(s, 'Math Operations/Sum', 'e = Tc - Tref', [230 20 260 90], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Product', 'Kp·e', [440 50 470 120]);
B(s, 'Math Operations/Product', 'Ki·e', [440 200 470 260]);
B(s, 'Math Operations/Gain', 'FF', [340 300 390 330], 'Gain', 'sb.ff');
B(s, 'Math Operations/Sum', 'u_raw', [540 60 570 330], 'Inputs', '+++', 'IconShape', 'rectangular');
B(s, 'Discontinuities/Saturation', 'chłodzenie 0..1', [620 175 660 215], 'UpperLimit', '1', 'LowerLimit', '0');
% Anti-windup: całkowanie wstrzymane, gdy pogłębiałoby nasycenie, i w czasie grzania
B(s, 'Logic and Bit Operations/Compare To Constant', 'u_raw ≥ 1', [620 390 680 420], 'relop', '>=', 'const', '1');
B(s, 'Logic and Bit Operations/Compare To Constant', 'u_raw ≤ 0', [620 450 680 480], 'relop', '<=', 'const', '0');
B(s, 'Logic and Bit Operations/Compare To Constant', 'e > 0', [620 510 680 540], 'relop', '>', 'const', '0');
B(s, 'Logic and Bit Operations/Compare To Constant', 'e < 0', [620 570 680 600], 'relop', '<', 'const', '0');
B(s, 'Logic and Bit Operations/Logical Operator', 'nasycenie górne', [720 395 760 445], 'Operator', 'AND');
B(s, 'Logic and Bit Operations/Logical Operator', 'nasycenie dolne', [720 515 760 565], 'Operator', 'AND');
B(s, 'Logic and Bit Operations/Logical Operator', 'całkuj', [800 440 840 540], 'Operator', 'NOR', 'Inputs', '3');
B(s, 'Signal Attributes/Data Type Conversion', 'na double', [870 475 920 505], 'OutDataTypeStr', 'double');
B(s, 'Math Operations/Product', 'Ki·e·całkuj', [960 230 990 290]);
B(s, 'Continuous/Integrator', 'z', [1030 245 1060 290], 'InitialCondition', '0', 'ExternalReset', 'rising');
% Grzanie przed ładowaniem
B(s, 'Sources/Constant', 'T_heat', [120 620 180 650], 'Value', 'sb.T_heat');
B(s, 'Logic and Bit Operations/Relational Operator', 'Tc < T_heat', [240 600 280 660], 'Operator', '<');
B(s, 'Math Operations/Sum', 'T_heat - Tc', [240 690 270 740], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Kh', [310 700 360 730], 'Gain', '-P.Kh');
B(s, 'Discontinuities/Saturation', 'grzanie -1..0', [400 700 440 730], 'UpperLimit', '0', 'LowerLimit', '-1');
B(s, 'Signal Routing/Switch', 'grzanie albo chłodzenie', [760 170 800 250], 'Criteria', 'u2 ~= 0');
set_param([s '/Tc_hat'], 'Position', [30 78 60 92]);
set_param([s '/Ts'], 'Position', [30 168 60 182]);
set_param([s '/Qgen_hat'], 'Position', [30 308 60 322]);
set_param([s '/ładowanie'], 'Position', [30 -98 60 -84]);
set_param([s '/u'], 'Position', [860 203 890 217]);
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('Ts/1', 'rho = Ts - Tchill/1'); W('rho = Ts - Tchill/1', 'Harmonogram k(rho)/1');
W('Harmonogram k(rho)/1', 'Kp0/1'); W('Harmonogram k(rho)/1', 'Ki0/1');
W('Tc_hat/1', 'e = Tc - Tref/1'); W('Tref/1', 'e = Tc - Tref/2'); W('Kp0/1', 'Kp·e/2');
W('Tref ładowania/1', 'Tref/1'); W('ładowanie/1', 'Tref/2'); W('Tref jazdy/1', 'Tref/3');
W('ładowanie/1', 'z/2'); W('e = Tc - Tref/1', 'Kp·e/1');
W('Ki0/1', 'Ki·e/1'); W('e = Tc - Tref/1', 'Ki·e/2');
W('Qgen_hat/1', 'FF/1');
W('Kp·e/1', 'u_raw/1'); W('z/1', 'u_raw/2'); W('FF/1', 'u_raw/3');
W('u_raw/1', 'chłodzenie 0..1/1');
W('u_raw/1', 'u_raw ≥ 1/1'); W('u_raw/1', 'u_raw ≤ 0/1');
W('e = Tc - Tref/1', 'e > 0/1'); W('e = Tc - Tref/1', 'e < 0/1');
W('u_raw ≥ 1/1', 'nasycenie górne/1'); W('e > 0/1', 'nasycenie górne/2');
W('u_raw ≤ 0/1', 'nasycenie dolne/1'); W('e < 0/1', 'nasycenie dolne/2');
W('nasycenie górne/1', 'całkuj/1'); W('nasycenie dolne/1', 'całkuj/2'); W('Tc < T_heat/1', 'całkuj/3');
W('całkuj/1', 'na double/1');
W('Ki·e/1', 'Ki·e·całkuj/1'); W('na double/1', 'Ki·e·całkuj/2'); W('Ki·e·całkuj/1', 'z/1');
W('Tc_hat/1', 'Tc < T_heat/1'); W('T_heat/1', 'Tc < T_heat/2');
W('T_heat/1', 'T_heat - Tc/1'); W('Tc_hat/1', 'T_heat - Tc/2');
W('T_heat - Tc/1', 'Kh/1'); W('Kh/1', 'grzanie -1..0/1');
W('grzanie -1..0/1', 'grzanie albo chłodzenie/1'); W('Tc < T_heat/1', 'grzanie albo chłodzenie/2');
W('chłodzenie 0..1/1', 'grzanie albo chłodzenie/3');
W('grzanie albo chłodzenie/1', 'u/1');
end

%% Pakiet 96s50p
function build_pack(s)
% Model elektryczny 1RC
B(s, 'Math Operations/Gain', 'I_cell = I:np', [100 40 160 70], 'Gain', '1/P.np');
add_resistance(s, 'Rezystancje', [100 120 200 220]);
B(s, 'Math Operations/Gain', '1:(3600 Q)', [260 40 320 70], 'Gain', '1/(3600*sb.Q_cell)');
B(s, 'Continuous/Integrator', 'SOC [-]', [360 40 390 70], 'InitialCondition', 'sb.soc0', ...
    'LimitOutput', 'on', 'UpperSaturationLimit', '1', 'LowerSaturationLimit', '0');
B(s, 'Math Operations/Product', 'R1·I', [260 110 290 150]);
B(s, 'Math Operations/Sum', 'R1·I - V1', [330 110 360 160], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:tau1', [390 120 440 150], 'Gain', '1/P.tau1');
B(s, 'Continuous/Integrator', 'V1 [V]', [480 120 510 150], 'InitialCondition', '0');
B(s, 'Lookup Tables/1-D Lookup Table', 'OCV(SOC)', [480 30 540 70], 'BreakpointsForDimension1', 'sb.soc_bp', ...
    'Table', 'sb.ocv', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Product', 'R0·I', [480 180 510 220]);
B(s, 'Math Operations/Sum', 'V_cell = OCV + V1 + R0·I', [600 60 630 210], 'Inputs', '+++', 'IconShape', 'rectangular');
% Straty cieplne
B(s, 'Math Operations/Product', 'I²R0', [560 240 590 280], 'Inputs', '**');
B(s, 'Math Operations/Math Function', 'V1²', [560 300 590 330], 'Operator', 'square');
B(s, 'Math Operations/Product', 'V1²:R1', [620 300 650 340], 'Inputs', '*/');
B(s, 'Math Operations/Sum', 'q_cell', [690 250 720 330], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Qgen = ns np q', [750 275 810 305], 'Gain', 'P.ns*P.np');
% Potencjał anody i litowanie
B(s, 'Lookup Tables/1-D Lookup Table', 'U_an(SOC)', [480 370 540 410], 'BreakpointsForDimension1', 'sb.soc_bp', ...
    'Table', 'sb.Uan', 'ExtrapMethod', 'Clip');
B(s, 'Discontinuities/Saturation', 'I ładowania', [260 450 300 480], 'UpperLimit', 'inf', 'LowerLimit', '0');
B(s, 'Math Operations/Product', 'I·R_an', [480 445 510 495]);
B(s, 'Math Operations/Sum', 'φ_an = U_an - I·R_an', [600 380 630 470], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '-k_pl', [690 440 740 470], 'Gain', '-P.k_pl');
B(s, 'Discontinuities/Saturation', 'udział litowania', [780 440 820 470], 'UpperLimit', 'P.f_pl_max', 'LowerLimit', '0');
% Układ chłodzenia i grzania
B(s, 'Discontinuities/Saturation', 'u chłodzenia', [100 560 140 590], 'UpperLimit', '1', 'LowerLimit', '0');
B(s, 'Math Operations/Gain', '-u', [100 650 140 680], 'Gain', '-1');
B(s, 'Discontinuities/Saturation', 'u grzania', [170 650 210 680], 'UpperLimit', '1', 'LowerLimit', '0');
B(s, 'Math Operations/Bias', 'Ts - Tchill', [170 520 230 550], 'Bias', '-P.T_chill');
B(s, 'Discontinuities/Saturation', 'max(Ts - Tchill, 0)', [260 520 300 550], 'UpperLimit', 'inf', 'LowerLimit', '0');
B(s, 'Math Operations/Product', 'Gcool·u·ΔT', [340 520 370 570]);
B(s, 'Math Operations/Gain', 'Gcool', [400 530 450 560], 'Gain', 'P.Gcool');
B(s, 'Math Operations/Gain', 'Qcool_max', [400 590 450 620], 'Gain', 'P.Qcool_max');
B(s, 'Math Operations/MinMax', 'Q chłodzenia', [490 540 530 620], 'Function', 'min', 'Inputs', '2');
B(s, 'Math Operations/Bias', 'Tfluid - Ts', [170 720 230 750], 'Bias', 'P.T_heat_fluid');
B(s, 'Math Operations/Gain', '-Ts', [100 720 140 750], 'Gain', '-1');
B(s, 'Discontinuities/Saturation', 'max(Tfluid - Ts, 0)', [260 720 300 750], 'UpperLimit', 'inf', 'LowerLimit', '0');
B(s, 'Math Operations/Product', 'Gcool·u·ΔTh', [340 690 370 740]);
B(s, 'Math Operations/Gain', 'Gcool grzania', [400 700 450 730], 'Gain', 'P.Gcool');
B(s, 'Math Operations/Gain', 'Qheat_max', [400 650 450 680], 'Gain', 'P.Qheat_max');
B(s, 'Math Operations/MinMax', 'Q grzania', [490 660 530 740], 'Function', 'min', 'Inputs', '2');
B(s, 'Math Operations/Sum', 'Q_act = Qch - Qgrz', [580 600 610 700], 'Inputs', '+-', 'IconShape', 'rectangular');
% Moc elektryczna układu termicznego
B(s, 'Math Operations/Abs', '|u|', [100 800 130 830]);
B(s, 'Math Operations/Product', '|u|³', [170 790 200 840], 'Inputs', '***');
B(s, 'Math Operations/Gain', 'P_pump', [240 800 290 830], 'Gain', 'P.P_pump');
B(s, 'Math Operations/Gain', '1:COP', [580 760 630 790], 'Gain', '1/P.COP');
B(s, 'Math Operations/Gain', '1:eta_heat', [580 810 630 840], 'Gain', '1/P.eta_heat');
B(s, 'Math Operations/Sum', 'P_aux = pompa + chiller + grzałka', [760 770 790 850], 'Inputs', '+++', 'IconShape', 'rectangular');
% Model cieplny z dwoma węzłami
B(s, 'Math Operations/Sum', 'Tc - Ts', [880 470 910 520], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Gcs', [940 480 990 510], 'Gain', 'P.Gcs');
B(s, 'Math Operations/Sum', 'Qgen - Q_cs', [1030 280 1060 330], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:Cc', [1090 290 1140 320], 'Gain', '1/P.Cc');
B(s, 'Continuous/Integrator', 'Tc [°C]', [1180 290 1210 320], 'InitialCondition', 'sb.T0');
B(s, 'Math Operations/Sum', 'Ts - Ta', [880 560 910 610], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Gamb', [940 570 990 600], 'Gain', 'P.Gamb');
B(s, 'Math Operations/Sum', 'Q_cs - Q_amb - Q_act', [1030 560 1060 660], 'Inputs', '+--', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:Cs', [1090 595 1140 625], 'Gain', '1/P.Cs');
B(s, 'Continuous/Integrator', 'Ts [°C]', [1180 595 1210 625], 'InitialCondition', 'sb.T0');
% Rezystancje liczone dla temperatury rdzenia
set_param([s '/I_pack'], 'Position', [20 48 50 62]);
set_param([s '/u'], 'Position', [20 568 50 582]);
set_param([s '/Ta'], 'Position', [820 575 850 589]);
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('I_pack/1', 'I_cell = I:np/1');
W('Tc [°C]/1', 'Rezystancje/1'); W('SOC [-]/1', 'Rezystancje/2');
W('I_cell = I:np/1', '1:(3600 Q)/1'); W('1:(3600 Q)/1', 'SOC [-]/1');
W('Rezystancje/2', 'R1·I/1'); W('I_cell = I:np/1', 'R1·I/2');
W('R1·I/1', 'R1·I - V1/1'); W('V1 [V]/1', 'R1·I - V1/2'); W('R1·I - V1/1', '1:tau1/1'); W('1:tau1/1', 'V1 [V]/1');
W('SOC [-]/1', 'OCV(SOC)/1');
W('Rezystancje/1', 'R0·I/1'); W('I_cell = I:np/1', 'R0·I/2');
W('OCV(SOC)/1', 'V_cell = OCV + V1 + R0·I/1'); W('V1 [V]/1', 'V_cell = OCV + V1 + R0·I/2'); W('R0·I/1', 'V_cell = OCV + V1 + R0·I/3');
W('R0·I/1', 'I²R0/1'); W('I_cell = I:np/1', 'I²R0/2');
W('V1 [V]/1', 'V1²/1'); W('V1²/1', 'V1²:R1/1'); W('Rezystancje/2', 'V1²:R1/2');
W('I²R0/1', 'q_cell/1'); W('V1²:R1/1', 'q_cell/2'); W('q_cell/1', 'Qgen = ns np q/1');
W('SOC [-]/1', 'U_an(SOC)/1'); W('I_cell = I:np/1', 'I ładowania/1');
W('I ładowania/1', 'I·R_an/1'); W('Rezystancje/3', 'I·R_an/2');
W('U_an(SOC)/1', 'φ_an = U_an - I·R_an/1'); W('I·R_an/1', 'φ_an = U_an - I·R_an/2');
W('φ_an = U_an - I·R_an/1', '-k_pl/1'); W('-k_pl/1', 'udział litowania/1');
W('u/1', 'u chłodzenia/1'); W('u/1', '-u/1'); W('-u/1', 'u grzania/1');
W('Ts [°C]/1', 'Ts - Tchill/1'); W('Ts - Tchill/1', 'max(Ts - Tchill, 0)/1');
W('u chłodzenia/1', 'Gcool·u·ΔT/1'); W('max(Ts - Tchill, 0)/1', 'Gcool·u·ΔT/2');
W('Gcool·u·ΔT/1', 'Gcool/1'); W('u chłodzenia/1', 'Qcool_max/1');
W('Gcool/1', 'Q chłodzenia/1'); W('Qcool_max/1', 'Q chłodzenia/2');
W('Ts [°C]/1', '-Ts/1'); W('-Ts/1', 'Tfluid - Ts/1'); W('Tfluid - Ts/1', 'max(Tfluid - Ts, 0)/1');
W('u grzania/1', 'Gcool·u·ΔTh/1'); W('max(Tfluid - Ts, 0)/1', 'Gcool·u·ΔTh/2');
W('Gcool·u·ΔTh/1', 'Gcool grzania/1'); W('u grzania/1', 'Qheat_max/1');
W('Gcool grzania/1', 'Q grzania/1'); W('Qheat_max/1', 'Q grzania/2');
W('Q chłodzenia/1', 'Q_act = Qch - Qgrz/1'); W('Q grzania/1', 'Q_act = Qch - Qgrz/2');
W('u/1', '|u|/1'); W('|u|/1', '|u|³/1'); W('|u|/1', '|u|³/2'); W('|u|/1', '|u|³/3'); W('|u|³/1', 'P_pump/1');
W('Q chłodzenia/1', '1:COP/1'); W('Q grzania/1', '1:eta_heat/1');
W('P_pump/1', 'P_aux = pompa + chiller + grzałka/1'); W('1:COP/1', 'P_aux = pompa + chiller + grzałka/2'); W('1:eta_heat/1', 'P_aux = pompa + chiller + grzałka/3');
W('Tc [°C]/1', 'Tc - Ts/1'); W('Ts [°C]/1', 'Tc - Ts/2'); W('Tc - Ts/1', 'Gcs/1');
W('Qgen = ns np q/1', 'Qgen - Q_cs/1'); W('Gcs/1', 'Qgen - Q_cs/2'); W('Qgen - Q_cs/1', '1:Cc/1'); W('1:Cc/1', 'Tc [°C]/1');
W('Ts [°C]/1', 'Ts - Ta/1'); W('Ta/1', 'Ts - Ta/2'); W('Ts - Ta/1', 'Gamb/1');
W('Gcs/1', 'Q_cs - Q_amb - Q_act/1'); W('Gamb/1', 'Q_cs - Q_amb - Q_act/2'); W('Q_act = Qch - Qgrz/1', 'Q_cs - Q_amb - Q_act/3');
W('Q_cs - Q_amb - Q_act/1', '1:Cs/1'); W('1:Cs/1', 'Ts [°C]/1');
out = {'Tc [°C]/1', 'Ts [°C]/1', 'SOC [-]/1', 'V1 [V]/1', 'V_cell = OCV + V1 + R0·I/1', 'Qgen = ns np q/1', 'φ_an = U_an - I·R_an/1', ...
       'udział litowania/1', 'Q_act = Qch - Qgrz/1', 'P_aux = pompa + chiller + grzałka/1', 'I_cell = I:np/1'};
nm = {'Tc', 'Ts', 'SOC', 'V1', 'V_cell', 'Qgen', 'phi_an', 'f_pl', 'Q_act', 'P_aux', 'I_cell'};
for k = 1:numel(out)
    set_param([s '/' nm{k}], 'Position', [1300 30+60*(k-1) 1330 44+60*(k-1)]);
    W(out{k}, [nm{k} '/1']);
end
end

%% Obserwator temperatury rdzenia
function build_observer(s)
B(s, 'Math Operations/Gain', 'I:np', [100 100 150 130], 'Gain', '1/P.np');
B(s, 'Math Operations/Math Function', 'I²', [180 100 210 130], 'Operator', 'square');
add_resistance(s, 'Rezystancje', [100 180 200 280]);
B(s, 'Math Operations/Sum', 'R0 + R1', [240 180 270 240], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Product', 'I²(R0 + R1)', [310 110 340 200]);
B(s, 'Math Operations/Gain', 'Qgen_hat = ns np q', [380 140 440 170], 'Gain', 'P.ns*P.np');
B(s, 'Math Operations/Sum', 'Tc_hat - Ts', [380 260 410 310], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Gcs', [440 270 490 300], 'Gain', 'P.Gcs');
B(s, 'Math Operations/Sum', 'Qgen_hat - Q_cs', [530 150 560 290], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:Cc', [590 205 640 235], 'Gain', '1/P.Cc');
B(s, 'Continuous/Integrator', 'Tc_hat [°C]', [680 205 710 235], 'InitialCondition', 'sb.T0');
set_param([s '/Ts'], 'Position', [20 328 50 342]);
set_param([s '/I_pack'], 'Position', [20 108 50 122]);
set_param([s '/SOC'], 'Position', [20 248 50 262]);
set_param([s '/Tc_hat'], 'Position', [780 213 810 227]);
set_param([s '/Qgen_hat'], 'Position', [780 148 810 162]);
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('I_pack/1', 'I:np/1'); W('I:np/1', 'I²/1');
W('Tc_hat [°C]/1', 'Rezystancje/1'); W('SOC/1', 'Rezystancje/2');
W('Rezystancje/1', 'R0 + R1/1'); W('Rezystancje/2', 'R0 + R1/2');
W('I²/1', 'I²(R0 + R1)/1'); W('R0 + R1/1', 'I²(R0 + R1)/2');
W('I²(R0 + R1)/1', 'Qgen_hat = ns np q/1');
W('Tc_hat [°C]/1', 'Tc_hat - Ts/1'); W('Ts/1', 'Tc_hat - Ts/2'); W('Tc_hat - Ts/1', 'Gcs/1');
W('Qgen_hat = ns np q/1', 'Qgen_hat - Q_cs/1'); W('Gcs/1', 'Qgen_hat - Q_cs/2');
W('Qgen_hat - Q_cs/1', '1:Cc/1'); W('1:Cc/1', 'Tc_hat [°C]/1');
W('Tc_hat [°C]/1', 'Tc_hat/1'); W('Qgen_hat = ns np q/1', 'Qgen_hat/1');
end

%% Wskaźniki
function build_metrics(s)
B(s, 'Continuous/Integrator', 'energia [J]', [120 40 150 70], 'InitialCondition', '0');
B(s, 'Math Operations/Gain', 'J na kWh', [190 40 240 70], 'Gain', '1/3.6e6');
B(s, 'Discontinuities/Saturation', 'I ładowania', [60 160 100 190], 'UpperLimit', 'inf', 'LowerLimit', '0');
B(s, 'Math Operations/Product', 'f_pl·I', [140 120 170 180]);
B(s, 'Math Operations/Gain', 'eta_irr:(3600 Q)', [200 135 260 165], 'Gain', 'P.eta_irr/3600/P.Q_cell_Ah*1e6');
B(s, 'Continuous/Integrator', 'litowanie [ppm]', [300 135 330 165], 'InitialCondition', '0');
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('P_aux/1', 'energia [J]/1'); W('energia [J]/1', 'J na kWh/1'); W('J na kWh/1', 'E_TM_kWh/1');
W('I_cell/1', 'I ładowania/1'); W('f_pl/1', 'f_pl·I/1'); W('I ładowania/1', 'f_pl·I/2');
W('f_pl·I/1', 'eta_irr:(3600 Q)/1'); W('eta_irr:(3600 Q)/1', 'litowanie [ppm]/1'); W('litowanie [ppm]/1', 'Q_pl_ppm/1');
end

%% Starzenie w sesji: model półempiryczny jak w aging_stress i aging_update
function build_aging(s)
B(s, 'Lookup Tables/1-D Lookup Table', 'f_cal(T)', [120 30 180 70], 'BreakpointsForDimension1', 'sb.T_bp', ...
    'Table', 'sb.gcal_T', 'ExtrapMethod', 'Clip');
B(s, 'Lookup Tables/1-D Lookup Table', 'f_cal(SOC)', [120 100 180 140], 'BreakpointsForDimension1', 'sb.soc_bp', ...
    'Table', 'sb.gcal_V', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Product', 'f_cal', [230 50 260 120]);
B(s, 'Math Operations/Gain', '1:86400', [300 70 350 100], 'Gain', '1/86400');
B(s, 'Continuous/Integrator', 't_eq [dni]', [390 70 420 100], 'InitialCondition', '0');
B(s, 'Math Operations/Bias', '+ t_eq,ref', [460 70 510 100], 'Bias', 'sb.teq_ref');
B(s, 'Sources/Constant', 'z_cal', [460 130 510 160], 'Value', 'P.z_cal');
B(s, 'Math Operations/Math Function', 't_eq^z', [550 70 590 140], 'Operator', 'pow');
B(s, 'Math Operations/Bias', '- t_eq,ref^z', [630 90 690 120], 'Bias', '-sb.teq_ref^P.z_cal');
B(s, 'Math Operations/Gain', 'k_cal [ppm]', [730 90 790 120], 'Gain', '1e6*P.k_cal');
B(s, 'Math Operations/Abs', '|I|', [120 230 150 260]);
B(s, 'Math Operations/Gain', 'C = |I|:Q', [190 280 240 310], 'Gain', '1/P.Q_cell_Ah');
B(s, 'Lookup Tables/1-D Lookup Table', 'f_C(C)', [280 275 340 315], 'BreakpointsForDimension1', 'sb.C_bp', ...
    'Table', 'sb.gC', 'ExtrapMethod', 'Clip');
B(s, 'Lookup Tables/1-D Lookup Table', 'f_cyc(T)', [280 340 340 380], 'BreakpointsForDimension1', 'sb.T_bp', ...
    'Table', 'sb.gcyc_T', 'ExtrapMethod', 'Clip');
B(s, 'Lookup Tables/1-D Lookup Table', 'f_S(SOC)', [280 405 340 445], 'BreakpointsForDimension1', 'sb.soc_bp', ...
    'Table', 'sb.gS', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Gain', '|I|:(2 Q 3600)', [190 225 250 255], 'Gain', '1/(7200*P.Q_cell_Ah)');
B(s, 'Math Operations/Product', 'szybkość FEC_eq', [390 240 420 420], 'Inputs', '4');
B(s, 'Continuous/Integrator', 'FEC_eq', [460 315 490 345], 'InitialCondition', '0');
B(s, 'Math Operations/Bias', '+ FEC_ref', [530 315 580 345], 'Bias', 'sb.FEC_ref');
B(s, 'Sources/Constant', 'z_cyc', [530 375 580 405], 'Value', 'P.z_cyc');
B(s, 'Math Operations/Math Function', 'FEC_eq^z', [620 315 660 385], 'Operator', 'pow');
B(s, 'Math Operations/Bias', '- FEC_ref^z', [700 335 760 365], 'Bias', '-sb.FEC_ref^P.z_cyc');
B(s, 'Math Operations/Gain', 'k_cyc [ppm]', [800 335 860 365], 'Gain', '1e6*P.k_cyc');
B(s, 'Math Operations/Sum', 'ΔQ = Q_cal + Q_cyc + Q_pl', [920 100 950 480], 'Inputs', '+++', 'IconShape', 'rectangular');
set_param([s '/Tc'], 'Position', [30 43 60 57]);
set_param([s '/SOC'], 'Position', [30 113 60 127]);
set_param([s '/I_cell'], 'Position', [30 238 60 252]);
set_param([s '/Q_pl_ppm'], 'Position', [30 473 60 487]);
set_param([s '/dQ_ppm'], 'Position', [1010 283 1040 297]);
set_param([s '/Q_cal_ppm'], 'Position', [1010 98 1040 112]);
set_param([s '/Q_cyc_ppm'], 'Position', [1010 343 1040 357]);
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('Tc/1', 'f_cal(T)/1'); W('SOC/1', 'f_cal(SOC)/1');
W('f_cal(T)/1', 'f_cal/1'); W('f_cal(SOC)/1', 'f_cal/2'); W('f_cal/1', '1:86400/1'); W('1:86400/1', 't_eq [dni]/1');
W('t_eq [dni]/1', '+ t_eq,ref/1'); W('+ t_eq,ref/1', 't_eq^z/1'); W('z_cal/1', 't_eq^z/2');
W('t_eq^z/1', '- t_eq,ref^z/1'); W('- t_eq,ref^z/1', 'k_cal [ppm]/1');
W('I_cell/1', '|I|/1'); W('|I|/1', 'C = |I|:Q/1'); W('C = |I|:Q/1', 'f_C(C)/1');
add_line(s, [80 50; 80 360; 275 360]); add_line(s, [100 120; 100 425; 275 425]);
W('|I|/1', '|I|:(2 Q 3600)/1');
W('|I|:(2 Q 3600)/1', 'szybkość FEC_eq/1'); W('f_C(C)/1', 'szybkość FEC_eq/2'); W('f_cyc(T)/1', 'szybkość FEC_eq/3'); W('f_S(SOC)/1', 'szybkość FEC_eq/4');
W('szybkość FEC_eq/1', 'FEC_eq/1'); W('FEC_eq/1', '+ FEC_ref/1'); W('+ FEC_ref/1', 'FEC_eq^z/1'); W('z_cyc/1', 'FEC_eq^z/2');
W('FEC_eq^z/1', '- FEC_ref^z/1'); W('- FEC_ref^z/1', 'k_cyc [ppm]/1');
W('k_cal [ppm]/1', 'ΔQ = Q_cal + Q_cyc + Q_pl/1'); W('k_cyc [ppm]/1', 'ΔQ = Q_cal + Q_cyc + Q_pl/2');
W('Q_pl_ppm/1', 'ΔQ = Q_cal + Q_cyc + Q_pl/3');
W('ΔQ = Q_cal + Q_cyc + Q_pl/1', 'dQ_ppm/1'); W('k_cal [ppm]/1', 'Q_cal_ppm/1'); W('k_cyc [ppm]/1', 'Q_cyc_ppm/1');
end

%% Monitor wymagań: wartości skrajne w czasie ładowania i czas przekroczeń
function build_monitor(s)
B(s, 'Logic and Bit Operations/Compare To Constant', 'ładuje', [100 400 160 430], 'relop', '>', 'const', '0.5');
B(s, 'Sources/Constant', '-100', [100 100 150 130], 'Value', '-100');
B(s, 'Signal Routing/Switch', 'Tc w ładowaniu', [220 30 260 130], 'Criteria', 'u2 ~= 0');
B(s, 'Math Operations/MinMax', 'max', [320 40 350 100], 'Function', 'max', 'Inputs', '2');
B(s, 'Discrete/Memory', 'poprzednie max', [320 130 360 160], 'InitialCondition', '-100');
B(s, 'Math Operations/Gain', 'V na mV', [100 200 150 230], 'Gain', '1000');
B(s, 'Sources/Constant', '1e4', [100 260 150 290], 'Value', '1e4');
B(s, 'Signal Routing/Switch', 'φ w ładowaniu', [220 190 260 290], 'Criteria', 'u2 ~= 0');
B(s, 'Math Operations/MinMax', 'min', [320 200 350 260], 'Function', 'min', 'Inputs', '2');
B(s, 'Discrete/Memory', 'poprzednie min', [320 290 360 320], 'InitialCondition', '1e4');
B(s, 'Logic and Bit Operations/Compare To Constant', 'Tc > 40°C', [100 480 160 510], 'relop', '>', 'const', 'P.T_lim');
B(s, 'Signal Attributes/Data Type Conversion', 'na double 1', [220 480 270 510], 'OutDataTypeStr', 'double');
B(s, 'Continuous/Integrator', 'czas Tc > 40°C [s]', [320 480 350 510], 'InitialCondition', '0');
B(s, 'Logic and Bit Operations/Compare To Constant', 'φ < 0', [100 560 160 590], 'relop', '<', 'const', '0');
B(s, 'Logic and Bit Operations/Logical Operator', 'litowanie w ładowaniu', [220 555 250 615], 'Operator', 'AND');
B(s, 'Signal Attributes/Data Type Conversion', 'na double 2', [290 570 340 600], 'OutDataTypeStr', 'double');
B(s, 'Continuous/Integrator', 'czas φ < 0 [s]', [380 570 410 600], 'InitialCondition', '0');
B(s, 'Math Operations/Sum', 'suma przekroczeń', [460 490 490 600], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Logic and Bit Operations/Compare To Constant', 'brak przekroczeń', [530 530 590 560], 'relop', '<=', 'const', '0');
B(s, 'Signal Attributes/Data Type Conversion', 'na double 3', [630 530 680 560], 'OutDataTypeStr', 'double');
set_param([s '/Tc'], 'Position', [30 43 60 57]);
set_param([s '/phi_an'], 'Position', [30 208 60 222]);
set_param([s '/ładowanie'], 'Position', [30 408 60 422]);
set_param([s '/Tc_max'], 'Position', [760 63 790 77]);
set_param([s '/phi_min_mV'], 'Position', [760 223 790 237]);
set_param([s '/t_Tc40_s'], 'Position', [760 488 790 502]);
set_param([s '/t_phi0_s'], 'Position', [760 578 790 592]);
set_param([s '/spełnione'], 'Position', [760 538 790 552]);
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('ładowanie/1', 'ładuje/1');
W('Tc/1', 'Tc w ładowaniu/1'); W('ładuje/1', 'Tc w ładowaniu/2'); W('-100/1', 'Tc w ładowaniu/3');
W('Tc w ładowaniu/1', 'max/1'); W('poprzednie max/1', 'max/2'); W('max/1', 'poprzednie max/1'); W('max/1', 'Tc_max/1');
W('phi_an/1', 'V na mV/1'); W('V na mV/1', 'φ w ładowaniu/1'); W('ładuje/1', 'φ w ładowaniu/2'); W('1e4/1', 'φ w ładowaniu/3');
W('φ w ładowaniu/1', 'min/1'); W('poprzednie min/1', 'min/2'); W('min/1', 'poprzednie min/1'); W('min/1', 'phi_min_mV/1');
W('Tc/1', 'Tc > 40°C/1'); W('Tc > 40°C/1', 'na double 1/1'); W('na double 1/1', 'czas Tc > 40°C [s]/1');
W('phi_an/1', 'φ < 0/1'); W('φ < 0/1', 'litowanie w ładowaniu/1'); W('ładuje/1', 'litowanie w ładowaniu/2');
W('litowanie w ładowaniu/1', 'na double 2/1'); W('na double 2/1', 'czas φ < 0 [s]/1');
W('czas Tc > 40°C [s]/1', 'suma przekroczeń/1'); W('czas φ < 0 [s]/1', 'suma przekroczeń/2');
W('suma przekroczeń/1', 'brak przekroczeń/1'); W('brak przekroczeń/1', 'na double 3/1'); W('na double 3/1', 'spełnione/1');
W('czas Tc > 40°C [s]/1', 't_Tc40_s/1'); W('czas φ < 0 [s]/1', 't_phi0_s/1');
end

%% Rezystancje ogniwa: R = R_ref fT(T) fS(SOC) fA(SOH)
function add_resistance(parent, name, pos)
s = new_sub(parent, name, pos, {'T', 'SOC'}, {'R0', 'R1', 'R_an'});
B(s, 'Lookup Tables/1-D Lookup Table', 'fT(T) Arrhenius', [120 30 180 70], 'BreakpointsForDimension1', 'sb.T_bp', ...
    'Table', 'sb.fT', 'ExtrapMethod', 'Clip');
B(s, 'Lookup Tables/1-D Lookup Table', 'fT anody', [120 230 180 270], 'BreakpointsForDimension1', 'sb.T_bp', ...
    'Table', 'sb.fTa', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Gain', '-0,2', [120 120 170 150], 'Gain', '-P.kR_soc');
B(s, 'Math Operations/Bias', 'fS = 1 + 0,2(0,5 - SOC)', [200 120 260 150], 'Bias', '1 + 0.5*P.kR_soc');
B(s, 'Math Operations/Product', 'fT·fS', [300 60 330 130]);
B(s, 'Math Operations/Gain', 'R0_ref fA', [380 40 440 70], 'Gain', 'P.R0_ref*sb.fA');
B(s, 'Math Operations/Gain', 'R1_ref fA', [380 120 440 150], 'Gain', 'P.R1_ref*sb.fA');
B(s, 'Math Operations/Gain', 'R_an_ref fA', [380 235 440 265], 'Gain', 'P.R_an_ref*sb.fA');
set_param([s '/T'], 'Position', [20 43 50 57]);
set_param([s '/SOC'], 'Position', [20 128 50 142]);
set_param([s '/R0'], 'Position', [500 48 530 62]);
set_param([s '/R1'], 'Position', [500 128 530 142]);
set_param([s '/R_an'], 'Position', [500 243 530 257]);
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('T/1', 'fT(T) Arrhenius/1'); W('T/1', 'fT anody/1');
W('SOC/1', '-0,2/1'); W('-0,2/1', 'fS = 1 + 0,2(0,5 - SOC)/1');
W('fT(T) Arrhenius/1', 'fT·fS/1'); W('fS = 1 + 0,2(0,5 - SOC)/1', 'fT·fS/2');
W('fT·fS/1', 'R0_ref fA/1'); W('fT·fS/1', 'R1_ref fA/1'); W('fT anody/1', 'R_an_ref fA/1');
W('R0_ref fA/1', 'R0/1'); W('R1_ref fA/1', 'R1/1'); W('R_an_ref fA/1', 'R_an/1');
mask(s, 'Rezystancje ogniwa', 'R = R_ref fT(T) (1 + 0,2 (0,5 - SOC)) (1 + 2,5 (1 - SOH)), fT z prawa Arrheniusa.', ...
    'R0, R1, R_an\n(T, SOC)', [0.97 0.97 0.90]);
end

%% Narzędzia
function s = new_sub(parent, name, pos, ins, outs)
s = [parent '/' name];
add_block('simulink/Ports & Subsystems/Subsystem', s, 'Position', pos);
delete_line(s, 'In1/1', 'Out1/1');
delete_block([s '/In1']); delete_block([s '/Out1']);
for k = 1:numel(ins)
    add_block('simulink/Sources/In1', [s '/' ins{k}], 'Position', [20 40+80*(k-1) 50 54+80*(k-1)]);
end
for k = 1:numel(outs)
    add_block('simulink/Sinks/Out1', [s '/' outs{k}], 'Position', [900 40+60*(k-1) 930 54+60*(k-1)]);
end
end

function B(sys, lib, name, pos, varargin)
add_block(['simulink/' lib], [sys '/' name], 'Position', pos, varargin{:});
end

% Etykiety From przy wejściach bloku, pusty tekst pomija wejście
function tag_in(model, blk, tags)
ph = get_param([model '/' blk], 'PortHandles');
for k = 1:numel(tags)
    if isempty(tags{k}), continue; end
    p = get_param(ph.Inport(k), 'Position');
    n = sprintf('%s do %s %d', tags{k}, blk, k);
    add_block('simulink/Signal Routing/From', [model '/' n], 'GotoTag', tags{k}, ...
        'Position', [p(1)-88 p(2)-8 p(1)-20 p(2)+8], 'ShowName', 'off');
    add_line(model, [n '/1'], sprintf('%s/%d', blk, k));
end
end

% Etykiety Goto przy wyjściach bloku, pusty tekst zamyka wyjście blokiem Terminator, '-' pomija
function tag_out(model, blk, tags)
ph = get_param([model '/' blk], 'PortHandles');
for k = 1:numel(tags)
    if strcmp(tags{k}, '-'), continue; end
    p = get_param(ph.Outport(k), 'Position');
    if isempty(tags{k})
        n = sprintf('koniec %s %d', blk, k);
        add_block('simulink/Sinks/Terminator', [model '/' n], 'Position', [p(1)+15 p(2)-6 p(1)+27 p(2)+6], 'ShowName', 'off');
    else
        n = ['Goto ' tags{k}];
        add_block('simulink/Signal Routing/Goto', [model '/' n], 'GotoTag', tags{k}, ...
            'Position', [p(1)+20 p(2)-8 p(1)+88 p(2)+8], 'ShowName', 'off');
    end
    add_line(model, sprintf('%s/%d', blk, k), [n '/1']);
end
end

function mask(blk, typ, opis, ikona, kolor)
m = Simulink.Mask.create(blk);
m.Type = typ;
m.Description = opis;
m.Display = sprintf('disp(''%s'')', ikona);
set_param(blk, 'BackgroundColor', sprintf('[%g %g %g]', kolor));
end

function note(sys, txt, pos)
try
    a = Simulink.Annotation(sys, txt);
    a.Position = pos;
catch
end
end
