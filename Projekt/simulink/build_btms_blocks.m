function model = build_btms_blocks(model)
%BUILD_BTMS_BLOCKS  Model Simulink sesji szybkiego ładowania zbudowany ze standardowych bloków.
%
%   build_btms_blocks() zapisuje model simulink/btms_bloki.slx.
%
%   Model nie zawiera bloków MATLAB Function. Każde równanie jest złożone
%   z bloków Integrator, Gain, Sum, Product, MinMax, Saturation, Switch,
%   Lookup Table i bloków logicznych. Stan obiektu całkują bloki Integrator
%   (czas ciągły, solver ode45). Podsystemy z maskami:
%     Regulator prądu ładowania   minimum limitów: ładowarka, profil SOC,
%                                 nadzór termiczny, tablica BMS, anoda, CV
%     Regulator temperatury GS-PI harmonogram k(rho), PI z anti-windupem,
%                                 sprzężenie w przód od strat, grzanie
%     Pakiet 96s50p               model elektryczny 1RC, potencjał anody,
%                                 układ chłodzenia i grzania, model cieplny
%                                 z dwoma węzłami
%     Obserwator Tc               estymata temperatury rdzenia z pomiaru Ts
%     Wskaźniki                   energia układu termicznego i litowanie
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
cur = new_sub(model, 'Regulator prądu ładowania', [300 60 470 200], {'SOC', 'Tc_hat', 'V1'}, {'I_pack'});
build_current(cur);
tc = new_sub(model, 'Regulator temperatury GS-PI', [300 320 470 460], {'Tc_hat', 'Ts', 'Qgen_hat'}, {'u'});
build_thermal_controller(tc);
pk = new_sub(model, 'Pakiet 96s50p', [640 60 820 460], {'I_pack', 'u', 'Ta'}, ...
    {'Tc', 'Ts', 'SOC', 'V1', 'V_cell', 'Qgen', 'phi_an', 'f_pl', 'Q_act', 'P_aux', 'I_cell'});
build_pack(pk);
ob = new_sub(model, 'Obserwator Tc', [300 540 470 640], {'Ts', 'I_pack', 'SOC'}, {'Tc_hat', 'Qgen_hat'});
build_observer(ob);
wk = new_sub(model, 'Wskaźniki', [1000 540 1150 640], {'P_aux', 'f_pl', 'I_cell'}, {'E_TM_kWh', 'Q_pl_ppm'});
build_metrics(wk);

mask(cur, 'Regulator prądu ładowania', ['I = min(I_ładowarki, I_profil(SOC), I_term(Tc), I_tablica(Tc), I_anoda, I_CV). ' ...
    'I_anoda = np (U_an(SOC) - phi_margin)/R_an(Tc), I_CV = np (Vmax - OCV - V1)/R0.'], 'Regulator\nprądu\nładowania', [0.86 0.93 1.0]);
mask(tc, 'Regulator temperatury GS-PI', ['rho = Ts - Tchill, k = 17/rho w granicach od 1 do 3, Kp = 0,0725 k, Ki = 47,5e-6 k. ' ...
    'u = sat(Kp e + z + FF), całkowanie wstrzymane przy nasyceniu, grzanie u = -min(1, Kh (T_heat - Tc)).'], ...
    'Regulator\ntemperatury\nGS-PI', [0.88 0.96 0.90]);
mask(pk, 'Pakiet 96s50p', ['Model elektryczny 1RC, potencjał anody, chłodzenie i grzanie, model cieplny z dwoma węzłami: ' ...
    'Cc dTc/dt = Qgen - Gcs (Tc - Ts), Cs dTs/dt = Gcs (Tc - Ts) - Gamb (Ts - Ta) - Qact.'], 'Pakiet\n96s50p\n60,5 kWh', [1.0 0.93 0.85]);
mask(ob, 'Obserwator Tc', 'Cc dTc_hat/dt = Qgen_hat - Gcs (Tc_hat - Ts), błąd zanika ze stałą Cc/Gcs = 95 s.', ...
    'Obserwator\nTc', [0.93 0.90 1.0]);
mask(wk, 'Wskaźniki', 'Energia układu termicznego [kWh] i trwała utrata pojemności przez litowanie [ppm].', ...
    'Wskaźniki', [0.95 0.95 0.95]);

%% Źródła, zatrzymanie, zapis
add_block('simulink/Sources/Constant', [model '/Ta'], 'Value', 'sb.Ta', 'Position', [520 400 570 430]);
B(model, 'Logic and Bit Operations/Compare To Constant', 'SOC osiągnął cel', [1000 120 1070 150], ...
    'relop', '>=', 'const', 'sb.soc_target - 1e-4');
B(model, 'Sinks/Stop Simulation', 'Stop', [1110 120 1140 150]);
B(model, 'Signal Routing/Mux', 'Mux T', [1080 30 1085 100], 'Inputs', '3');
B(model, 'Sinks/Scope', 'Temperatury', [1130 50 1160 80]);
B(model, 'Sinks/Scope', 'Prąd i potencjał anody', [1130 200 1160 230], 'NumInputPorts', '2');
logs = {'log_Tc', 'log_Ts', 'log_SOC', 'log_V', 'log_I', 'log_u', 'log_phi', 'log_Tc_hat', 'log_E', 'log_Qpl'};
tags = {'Tc', 'Ts', 'SOC', 'V', 'I', 'u', 'phi', 'Tc_hat', 'E', 'Qpl'};
for k = 1:numel(logs)
    y = 20 + 50*(k-1);
    add_block('simulink/Signal Routing/From', [model '/From ' tags{k}], 'GotoTag', tags{k}, 'Position', [1240 y 1290 y+25]);
    add_block('simulink/Sinks/To Workspace', [model '/' logs{k}], 'VariableName', logs{k}, ...
        'SaveFormat', 'Array', 'Position', [1330 y 1400 y+25]);
end
add_block('simulink/Sinks/To Workspace', [model '/log_t'], 'VariableName', 'log_t', 'SaveFormat', 'Array', ...
    'Position', [1330 520 1400 545]);
B(model, 'Sources/Clock', 'Czas', [1260 520 1290 545]);

%% Połączenia
W = @(a, b) add_line(model, a, b, 'autorouting', 'smart');
W('Regulator prądu ładowania/1', 'Pakiet 96s50p/1');
W('Regulator temperatury GS-PI/1', 'Pakiet 96s50p/2');
W('Ta/1', 'Pakiet 96s50p/3');
W('Pakiet 96s50p/3', 'Regulator prądu ładowania/1');
W('Obserwator Tc/1', 'Regulator prądu ładowania/2');
W('Pakiet 96s50p/4', 'Regulator prądu ładowania/3');
W('Obserwator Tc/1', 'Regulator temperatury GS-PI/1');
W('Pakiet 96s50p/2', 'Regulator temperatury GS-PI/2');
W('Obserwator Tc/2', 'Regulator temperatury GS-PI/3');
W('Pakiet 96s50p/2', 'Obserwator Tc/1');
W('Regulator prądu ładowania/1', 'Obserwator Tc/2');
W('Pakiet 96s50p/3', 'Obserwator Tc/3');
W('Pakiet 96s50p/10', 'Wskaźniki/1');
W('Pakiet 96s50p/8', 'Wskaźniki/2');
W('Pakiet 96s50p/11', 'Wskaźniki/3');
W('Pakiet 96s50p/3', 'SOC osiągnął cel/1');
W('SOC osiągnął cel/1', 'Stop/1');
W('Pakiet 96s50p/1', 'Mux T/1');
W('Pakiet 96s50p/2', 'Mux T/2');
W('Obserwator Tc/1', 'Mux T/3');
W('Mux T/1', 'Temperatury/1');
W('Regulator prądu ładowania/1', 'Prąd i potencjał anody/1');
W('Pakiet 96s50p/7', 'Prąd i potencjał anody/2');
% Zapis wyników przez bloki Goto i From
src = {'Pakiet 96s50p/1', 'Pakiet 96s50p/2', 'Pakiet 96s50p/3', 'Pakiet 96s50p/5', 'Regulator prądu ładowania/1', ...
       'Regulator temperatury GS-PI/1', 'Pakiet 96s50p/7', 'Obserwator Tc/1', 'Wskaźniki/1', 'Wskaźniki/2'};
ypk = @(k) round(60 + 400*(k - 0.5)/11);
gpos = {[850 ypk(1)-8 900 ypk(1)+8], [850 ypk(2)-8 900 ypk(2)+8], [850 ypk(3)-8 900 ypk(3)+8], [850 ypk(5)-8 900 ypk(5)+8], ...
        [500 150 550 166], [500 470 550 486], [850 ypk(7)-8 900 ypk(7)+8], [500 650 550 666], [1170 557 1220 573], [1170 607 1220 623]};
for k = 1:numel(logs)
    add_block('simulink/Signal Routing/Goto', [model '/Goto ' tags{k}], 'GotoTag', tags{k}, 'Position', gpos{k});
    W(src{k}, ['Goto ' tags{k} '/1']);
    W(['From ' tags{k} '/1'], [logs{k} '/1']);
end
W('Czas/1', 'log_t/1');
names = {'Tc', 'Ts', 'SOC', 'V1', 'V_cell', 'Qgen', 'phi_an', 'f_pl', 'Q_act', 'P_aux', 'I_cell'};
ph = get_param([model '/Pakiet 96s50p'], 'PortHandles');
for k = 1:numel(names)
    h = get_param(ph.Outport(k), 'Line');
    if h > 0, set_param(h, 'Name', names{k}); end
end

note(model, ['Szybkie ładowanie od 20 do 80% SOC, model ze standardowych bloków Simulinka' newline ...
    'Parametry: btms_blocks_params(Ta, strategia). Porównanie ze skryptem MATLAB: run_simulink_blocks' newline ...
    'Karol Fabianek, Paweł Fortuna. Sterowanie adaptacyjne i odporne, Politechnika Opolska'], [40 700 700 760]);
save_system(model, f);
close_system(model, 0);
fprintf('   model Simulink z bloków zapisany: %s\n', f);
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
W('min/1', 'I ≥ 0/1'); W('I ≥ 0/1', 'I_pack/1');
set_param([s '/SOC'], 'Position', [30 90 60 104]);
set_param([s '/Tc_hat'], 'Position', [30 190 60 204]);
set_param([s '/V1'], 'Position', [30 640 60 654]);
set_param([s '/I_pack'], 'Position', [850 293 880 307]);
end

%% Regulator temperatury GS-PI
function build_thermal_controller(s)
B(s, 'Math Operations/Bias', 'rho = Ts - Tchill', [120 160 190 190], 'Bias', '-P.T_chill');
B(s, 'Lookup Tables/1-D Lookup Table', 'Harmonogram k(rho)', [230 150 300 200], 'BreakpointsForDimension1', 'sb.rho_bp', ...
    'Table', 'sb.k_tab', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Gain', 'Kp0', [340 130 390 160], 'Gain', 'P.Kp');
B(s, 'Math Operations/Gain', 'Ki0', [340 190 390 220], 'Gain', 'P.Ki');
B(s, 'Math Operations/Bias', 'e = Tc - Tref', [120 40 190 70], 'Bias', '-sb.Tref');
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
B(s, 'Continuous/Integrator', 'z', [1030 245 1060 275], 'InitialCondition', '0');
% Grzanie przed ładowaniem
B(s, 'Sources/Constant', 'T_heat', [120 620 180 650], 'Value', 'sb.T_heat');
B(s, 'Logic and Bit Operations/Relational Operator', 'Tc < T_heat', [240 600 280 660], 'Operator', '<');
B(s, 'Math Operations/Sum', 'T_heat - Tc', [240 690 270 740], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Kh', [310 700 360 730], 'Gain', '-P.Kh');
B(s, 'Discontinuities/Saturation', 'grzanie -1..0', [400 700 440 730], 'UpperLimit', '0', 'LowerLimit', '-1');
B(s, 'Signal Routing/Switch', 'grzanie albo chłodzenie', [760 170 800 250], 'Criteria', 'u2 ~= 0');
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('Ts/1', 'rho = Ts - Tchill/1'); W('rho = Ts - Tchill/1', 'Harmonogram k(rho)/1');
W('Harmonogram k(rho)/1', 'Kp0/1'); W('Harmonogram k(rho)/1', 'Ki0/1');
W('Tc_hat/1', 'e = Tc - Tref/1'); W('Kp0/1', 'Kp·e/2'); W('e = Tc - Tref/1', 'Kp·e/1');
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
set_param([s '/Tc_hat'], 'Position', [30 48 60 62]);
set_param([s '/Ts'], 'Position', [30 168 60 182]);
set_param([s '/Qgen_hat'], 'Position', [30 308 60 322]);
set_param([s '/u'], 'Position', [860 203 890 217]);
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
B(s, 'Discontinuities/Saturation', 'I ładowania', [260 420 300 450], 'UpperLimit', 'inf', 'LowerLimit', '0');
B(s, 'Math Operations/Product', 'I·R_an', [480 420 510 470]);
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
B(s, 'Math Operations/Sum', 'P_aux = pompa + chiller + grzałka', [690 770 720 850], 'Inputs', '+++', 'IconShape', 'rectangular');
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
set_param([s '/I_pack'], 'Position', [20 48 50 62]);
set_param([s '/u'], 'Position', [20 568 50 582]);
set_param([s '/Ta'], 'Position', [800 600 830 614]);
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
set_param([s '/Ts'], 'Position', [20 328 50 342]);
set_param([s '/I_pack'], 'Position', [20 108 50 122]);
set_param([s '/SOC'], 'Position', [20 248 50 262]);
set_param([s '/Tc_hat'], 'Position', [780 213 810 227]);
set_param([s '/Qgen_hat'], 'Position', [780 148 810 162]);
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
W = @(a, b) add_line(s, a, b, 'autorouting', 'smart');
W('T/1', 'fT(T) Arrhenius/1'); W('T/1', 'fT anody/1');
W('SOC/1', '-0,2/1'); W('-0,2/1', 'fS = 1 + 0,2(0,5 - SOC)/1');
W('fT(T) Arrhenius/1', 'fT·fS/1'); W('fS = 1 + 0,2(0,5 - SOC)/1', 'fT·fS/2');
W('fT·fS/1', 'R0_ref fA/1'); W('fT·fS/1', 'R1_ref fA/1'); W('fT anody/1', 'R_an_ref fA/1');
W('R0_ref fA/1', 'R0/1'); W('R1_ref fA/1', 'R1/1'); W('R_an_ref fA/1', 'R_an/1');
set_param([s '/T'], 'Position', [20 43 50 57]);
set_param([s '/SOC'], 'Position', [20 128 50 142]);
set_param([s '/R0'], 'Position', [500 48 530 62]);
set_param([s '/R1'], 'Position', [500 128 530 142]);
set_param([s '/R_an'], 'Position', [500 243 530 257]);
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
