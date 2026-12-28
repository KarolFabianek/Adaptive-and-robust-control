function model = build_bench_blocks(model)
%BUILD_BENCH_BLOCKS  Stanowisko do porównania regulatorów chłodzenia ze standardowych bloków.
%
%   build_bench_blocks() zapisuje model simulink/btms_regulatory.slx.
%
%   Podsystemy: przebieg próby, cztery regulatory (PI i GS, sprzężenie od
%   stanu LQI albo H-nieskończoność, ślizgowy SMC, adaptacyjny MRAC), wybór
%   regulatora, napęd chłodzenia, pakiet i obserwator Tc. Model nie zawiera
%   bloków MATLAB Function. Parametry: bench_blocks_params(ctrl, theta).
if nargin < 1, model = 'btms_regulatory'; end
here = fileparts(mfilename('fullpath'));
load_system('simulink');
if bdIsLoaded(model), close_system(model, 0); end
f = fullfile(here, [model '.slx']);
if exist(f, 'file'), delete(f); end
new_system(model);
set_param(model, 'Solver', 'ode45', 'StopTime', 'sb.t_stop', 'MaxStep', '5', 'RelTol', '1e-6', ...
    'SaveOutput', 'off', 'SaveTime', 'off', 'SignalLogging', 'off', 'ReturnWorkspaceOutputs', 'on');
set_param(model, 'InitFcn', sprintf(['if ~(exist(''P'', ''var'') && exist(''sb'', ''var'') && isfield(sb, ''nr''))\n' ...
    '    addpath(fileparts(get_param(bdroot, ''FileName'')));\n    bench_blocks_params(''MRAC'');\nend']));

%% Podsystemy
sc = new_sub(model, 'Przebieg próby', [60 90 200 210], {}, {'Q', 'Tref', 'theta'});
build_scenario(sc);
r1 = new_sub(model, 'Regulator PI i GS', [420 60 600 160], {'Tc_hat', 'Ts', 'Tref', 'Q'}, {'u'});
build_pi(r1);
r2 = new_sub(model, 'Regulator LQI i H∞', [420 220 600 300], {'Tc_hat', 'Ts', 'Tref'}, {'u'});
build_state_feedback(r2);
r3 = new_sub(model, 'Regulator ślizgowy SMC', [420 360 600 460], {'Tc_hat', 'Ts', 'Tref', 'Q'}, {'u'});
build_smc(r3);
r4 = new_sub(model, 'Regulator adaptacyjny MRAC', [420 520 600 640], {'Tc_hat', 'Ts', 'Tref', 'Q'}, {'u', 'Tc_m', 'eta'});
build_mrac(r4);
pk = new_sub(model, 'Pakiet 96s50p', [980 290 1130 410], {'u', 'Q', 'theta'}, {'Tc', 'Ts'});
build_plant(pk, false);
ob = new_sub(model, 'Obserwator Tc', [980 500 1130 580], {'Ts', 'Q'}, {'Tc_hat'});
build_observer(ob);
wk = new_sub(model, 'Wskaźniki', [980 660 1130 740], {'Tc', 'Tref'}, {'rms', 'max'});
build_metrics(wk);

mask(sc, 'Przebieg próby', ['Straty 1, 3, 1,5 i 1 kW, zmiana Tref z 30 na 27°C w 90. minucie, ' ...
    'spadek sprawności chłodzenia do theta w 120. minucie.'], 'Przebieg\npróby', [1.0 0.97 0.80]);
mask(r1, 'Regulator PI i GS', ['u = sat(Kp k(rho) e + z + FF), dz/dt = Ki k(rho) e, k = 17/rho w granicach od 1 do 3. ' ...
    'Dla PI k = 1.'], 'PI, GS, GS-FF', [0.88 0.96 0.90]);
mask(r2, 'Regulator LQI i H∞', 'u = sat(-K1 e - K2 (Ts - Tref) - K3 z), dz/dt = e. K z równania Riccatiego.', ...
    'LQI, H∞', [0.86 0.93 1.0]);
mask(r3, 'Regulator ślizgowy SMC', 's = Ts - (Tref - Q/Gcs), u = sat(u_eq + sat(s/0,8)).', 'SMC', [0.93 0.93 0.93]);
mask(r4, 'Regulator adaptacyjny MRAC', ['u = sat((1 - th) u_LQI), dth/dt = gam u_LQI (x - x_m)''PB. ' ...
    'Model odniesienia x_m to pakiet nominalny z LQI. eta = 1/(1 - th) to estymata sprawności chłodzenia.'], ...
    'MRAC', [0.98 0.90 0.90]);
mask(pk, 'Pakiet 96s50p', ['Cc dTc/dt = Q - Gcs (Tc - Ts), Cs dTs/dt = Gcs (Tc - Ts) - Gamb (Ts - Ta) - Qchl, ' ...
    'Qchl = u theta min(6,5 kW, Gcool (Ts - Tchill)).'], 'Pakiet\n96s50p', [1.0 0.93 0.85]);
mask(ob, 'Obserwator Tc', 'Cc dTc_hat/dt = Q - Gcs (Tc_hat - Ts).', 'Obserwator Tc', [0.93 0.90 1.0]);
mask(wk, 'Wskaźniki', 'RMS uchybu Tc i największy uchyb od 20. do 90. minuty.', 'Wskaźniki', [0.95 0.95 0.95]);

%% Wybór regulatora, napęd, wyniki
B(model, 'Sources/Constant', 'Numer regulatora', [690 230 740 260], 'Value', 'sb.nr');
B(model, 'Signal Routing/Multiport Switch', 'Wybór regulatora', [780 225 820 405], 'Inputs', '4');
B(model, 'Continuous/Transfer Fcn', 'Napęd chłodzenia', [860 297 940 333], 'NamePlacement', 'alternate', 'Numerator', '1', 'Denominator', '[sb.tau 1]');
B(model, 'Sinks/Scope', 'Temperatury', [1290 60 1320 130], 'NumInputPorts', '3');
B(model, 'Sinks/Scope', 'Sterowanie i sprawność', [1290 180 1320 230], 'NumInputPorts', '2');
B(model, 'Sinks/Display', 'RMS uchybu [K]', [1230 655 1350 685], 'Format', 'short');
B(model, 'Sinks/Display', 'Największy uchyb [K]', [1230 720 1350 750], 'Format', 'short');
logs = {'Tc', 'Ts', 'Tc_hat', 'u', 'eta', 'Tc_m'};
for k = 1:numel(logs)
    y = 60 + 60*(k-1);
    B(model, 'Sinks/To Workspace', ['log_' logs{k}], [1540 y 1610 y+26], 'VariableName', ['log_' logs{k}], 'SaveFormat', 'Array');
    tag_in(model, ['log_' logs{k}], logs(k));
end
B(model, 'Sources/Clock', 'Czas', [1470 420 1500 446]);
B(model, 'Sinks/To Workspace', 'log_t', [1540 420 1610 446], 'VariableName', 'log_t', 'SaveFormat', 'Array');

W = @(a, b) add_line(model, a, b, 'autorouting', 'smart');
reg = {'Regulator PI i GS', 'Regulator LQI i H∞', 'Regulator ślizgowy SMC', 'Regulator adaptacyjny MRAC'};
for k = 1:4, W([reg{k} '/1'], sprintf('Wybór regulatora/%d', k + 1)); end
W('Numer regulatora/1', 'Wybór regulatora/1');
W('Wybór regulatora/1', 'Napęd chłodzenia/1'); W('Napęd chłodzenia/1', 'Pakiet 96s50p/1');
W('Wskaźniki/1', 'RMS uchybu [K]/1'); W('Wskaźniki/2', 'Największy uchyb [K]/1'); W('Czas/1', 'log_t/1');
B(model, 'Signal Routing/Goto', 'Goto u', [860 230 910 246], 'GotoTag', 'u', 'ShowName', 'off');
W('Wybór regulatora/1', 'Goto u/1');
tag_out(model, 'Przebieg próby', {'Q', 'Tref', 'theta'});
tag_in(model, 'Regulator PI i GS', {'Tc_hat', 'Ts', 'Tref', 'Q'});
tag_in(model, 'Regulator LQI i H∞', {'Tc_hat', 'Ts', 'Tref'});
tag_in(model, 'Regulator ślizgowy SMC', {'Tc_hat', 'Ts', 'Tref', 'Q'});
tag_in(model, 'Regulator adaptacyjny MRAC', {'Tc_hat', 'Ts', 'Tref', 'Q'});
tag_out(model, 'Regulator adaptacyjny MRAC', {'-', 'Tc_m', 'eta'});
tag_in(model, 'Pakiet 96s50p', {'', 'Q', 'theta'}); tag_out(model, 'Pakiet 96s50p', {'Tc', 'Ts'});
tag_in(model, 'Obserwator Tc', {'Ts', 'Q'}); tag_out(model, 'Obserwator Tc', {'Tc_hat'});
tag_in(model, 'Wskaźniki', {'Tc', 'Tref'});
tag_in(model, 'Temperatury', {'Tc', 'Tref', 'Tc_m'}); tag_in(model, 'Sterowanie i sprawność', {'u', 'eta'});
note(model, ['Stanowisko do porównania regulatorów chłodzenia (E24). Model ze standardowych bloków, bez MATLAB Function.' newline ...
    'Wybór: bench_blocks_params(''PI'' | ''GS'' | ''GS_FF'' | ''LQI'' | ''HINF'' | ''SMC'' | ''MRAC'', sprawność_po_awarii), potem Run.' newline ...
    'Porównanie ze skryptem MATLAB: run_bench_blocks' newline ...
    'Karol Fabianek, Paweł Fortuna. Sterowanie adaptacyjne i odporne, Politechnika Opolska'], [60 800 900 880]);
save_system(model, f);
close_system(model, 0);
fprintf('   model stanowiska regulatorów zapisany: %s\n', f);
end

%% Przebieg próby: suma skoków
function build_scenario(s)
B(s, 'Sources/Constant', '1 kW', [60 40 110 70], 'Value', '1000');
B(s, 'Sources/Step', '20 min: +2 kW', [60 100 90 130], 'Time', '1200', 'Before', '0', 'After', '2000');
B(s, 'Sources/Step', '60 min: -1,5 kW', [60 170 90 200], 'Time', '3600', 'Before', '0', 'After', '-1500');
B(s, 'Sources/Step', '150 min: -0,5 kW', [60 240 90 270], 'Time', '9000', 'Before', '0', 'After', '-500');
B(s, 'Math Operations/Sum', 'straty', [200 40 230 270], 'Inputs', '++++', 'IconShape', 'rectangular');
B(s, 'Sources/Step', '90 min: Tref 30 na 27°C', [60 320 90 350], 'Time', '5400', 'Before', '30', 'After', '27');
B(s, 'Sources/Step', '120 min: awaria', [60 400 90 430], 'Time', '7200', 'Before', '1', 'After', 'sb.theta');
ports(s, {'Q', 320, 155; 'Tref', 320, 335; 'theta', 320, 415});
W = wire(s);
W('1 kW/1', 'straty/1'); W('20 min: +2 kW/1', 'straty/2'); W('60 min: -1,5 kW/1', 'straty/3'); W('150 min: -0,5 kW/1', 'straty/4');
W('straty/1', 'Q/1'); W('90 min: Tref 30 na 27°C/1', 'Tref/1'); W('120 min: awaria/1', 'theta/1');
end

%% PI i gain scheduling
function build_pi(s)
B(s, 'Math Operations/Sum', 'e = Tc - Tref', [130 50 160 100], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Bias', 'rho = Ts - Tchill', [120 170 190 200], 'Bias', '-P.T_chill');
B(s, 'Lookup Tables/1-D Lookup Table', 'Harmonogram k(rho)', [240 160 310 210], 'BreakpointsForDimension1', 'sb.rho_bp', ...
    'Table', 'sb.k_tab', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Product', 'k·e', [370 60 400 130]);
B(s, 'Math Operations/Gain', 'Kp', [460 45 510 75], 'Gain', 'P.Kp');
B(s, 'Math Operations/Gain', 'Ki', [460 125 510 155], 'Gain', 'P.Ki');
B(s, 'Math Operations/Gain', 'FF', [460 265 510 295], 'Gain', 'sb.ff');
add_antiwindup(s, 'Całkowanie', [580 120 680 200]);
B(s, 'Math Operations/Sum', 'u_raw', [750 40 780 290], 'Inputs', '+++', 'IconShape', 'rectangular');
B(s, 'Discontinuities/Saturation', '0..1', [830 150 870 180], 'UpperLimit', '1', 'LowerLimit', '0');
ports(s, {'Tc_hat', 40, 62; 'Tref', 40, 88; 'Ts', 40, 185; 'Q', 40, 280; 'u', 930, 165});
W = wire(s);
W('Tc_hat/1', 'e = Tc - Tref/1'); W('Tref/1', 'e = Tc - Tref/2'); W('Ts/1', 'rho = Ts - Tchill/1');
W('rho = Ts - Tchill/1', 'Harmonogram k(rho)/1'); W('e = Tc - Tref/1', 'k·e/1'); W('Harmonogram k(rho)/1', 'k·e/2');
W('k·e/1', 'Kp/1'); W('k·e/1', 'Ki/1'); W('Q/1', 'FF/1'); W('Ki/1', 'Całkowanie/1');
W('Kp/1', 'u_raw/1'); W('Całkowanie/1', 'u_raw/2'); W('FF/1', 'u_raw/3');
W('u_raw/1', '0..1/1'); W('0..1/1', 'u/1'); W('u_raw/1', 'Całkowanie/2');
end

%% LQI i H-nieskończoność: sprzężenie od stanu z całką uchybu
function build_state_feedback(s)
B(s, 'Math Operations/Sum', 'e = Tc - Tref', [130 50 160 100], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Sum', 'Ts - Tref', [130 150 160 200], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '-K1', [460 60 510 90], 'Gain', '-sb.K(1)');
B(s, 'Math Operations/Gain', '-K2', [460 160 510 190], 'Gain', '-sb.K(2)');
B(s, 'Math Operations/Gain', '-K3', [460 275 510 305], 'Gain', '-sb.K(3)');
add_antiwindup(s, 'Całkowanie', [280 250 380 330]);
B(s, 'Math Operations/Sum', 'u_raw', [580 60 610 310], 'Inputs', '+++', 'IconShape', 'rectangular');
B(s, 'Discontinuities/Saturation', '0..1', [670 170 710 200], 'UpperLimit', '1', 'LowerLimit', '0');
ports(s, {'Tc_hat', 40, 62; 'Tref', 40, 125; 'Ts', 40, 162; 'u', 770, 185});
W = wire(s);
W('Tc_hat/1', 'e = Tc - Tref/1'); W('Tref/1', 'e = Tc - Tref/2'); W('Ts/1', 'Ts - Tref/1'); W('Tref/1', 'Ts - Tref/2');
W('e = Tc - Tref/1', '-K1/1'); W('Ts - Tref/1', '-K2/1'); W('e = Tc - Tref/1', 'Całkowanie/1'); W('Całkowanie/1', '-K3/1');
W('-K1/1', 'u_raw/1'); W('-K2/1', 'u_raw/2'); W('-K3/1', 'u_raw/3'); W('u_raw/1', '0..1/1'); W('0..1/1', 'u/1');
W('u_raw/1', 'Całkowanie/2');
end

%% Regulator ślizgowy z warstwą graniczną
function build_smc(s)
B(s, 'Math Operations/Gain', '1:Gcs', [120 45 170 75], 'Gain', '1/P.Gcs');
B(s, 'Math Operations/Sum', 's = Ts - Tref + Q:Gcs', [250 40 280 130], 'Inputs', '++-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:fi', [340 70 390 100], 'Gain', '1/0.8');
B(s, 'Discontinuities/Saturation', 'sat(s:fi)', [440 70 480 100], 'UpperLimit', '1', 'LowerLimit', '-1');
B(s, 'Math Operations/Sum', 'Tc_hat - Ts', [250 180 280 230], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Gcs', [340 190 390 220], 'Gain', 'P.Gcs');
B(s, 'Math Operations/Bias', 'Ts - Ta', [235 270 285 300], 'Bias', '-sb.Ta');
B(s, 'Math Operations/Gain', 'Gamb', [340 270 390 300], 'Gain', 'P.Gamb');
B(s, 'Math Operations/Sum', 'bilans', [440 190 470 300], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Bias', 'Ts - Tchill', [235 350 285 380], 'Bias', '-P.T_chill');
B(s, 'Math Operations/Gain', 'Gcool', [340 350 390 380], 'Gain', 'P.Gcool');
B(s, 'Discontinuities/Saturation', '0,5..6,5 kW', [440 350 480 380], 'UpperLimit', 'P.Qcool_max', 'LowerLimit', '500');
B(s, 'Math Operations/Product', 'u_eq', [550 230 580 370], 'Inputs', '*/');
B(s, 'Math Operations/Sum', 'u_raw', [640 70 670 310], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Discontinuities/Saturation', '0..1', [720 175 760 205], 'UpperLimit', '1', 'LowerLimit', '0');
ports(s, {'Q', 40, 60; 'Tref', 40, 115; 'Tc_hat', 40, 192; 'Ts', 40, 285; 'u', 820, 190});
W = wire(s);
W('Q/1', '1:Gcs/1'); W('1:Gcs/1', 's = Ts - Tref + Q:Gcs/1'); W('Ts/1', 's = Ts - Tref + Q:Gcs/2'); W('Tref/1', 's = Ts - Tref + Q:Gcs/3');
W('s = Ts - Tref + Q:Gcs/1', '1:fi/1'); W('1:fi/1', 'sat(s:fi)/1'); W('sat(s:fi)/1', 'u_raw/1');
W('Tc_hat/1', 'Tc_hat - Ts/1'); W('Ts/1', 'Tc_hat - Ts/2'); W('Tc_hat - Ts/1', 'Gcs/1'); W('Gcs/1', 'bilans/1');
W('Ts/1', 'Ts - Ta/1'); W('Ts - Ta/1', 'Gamb/1'); W('Gamb/1', 'bilans/2');
W('Ts/1', 'Ts - Tchill/1'); W('Ts - Tchill/1', 'Gcool/1'); W('Gcool/1', '0,5..6,5 kW/1');
W('bilans/1', 'u_eq/1'); W('0,5..6,5 kW/1', 'u_eq/2'); W('u_eq/1', 'u_raw/2'); W('u_raw/1', '0..1/1'); W('0..1/1', 'u/1');
end

%% MRAC: regulator bazowy LQI, model odniesienia i prawo adaptacji
function build_mrac(s)
B(s, 'Math Operations/Sum', 'e = Tc - Tref', [150 50 180 100], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Sum', 'Ts - Tref', [150 140 180 190], 'Inputs', '+-', 'IconShape', 'rectangular');
add_antiwindup(s, 'Całkowanie', [260 220 360 300]);
B(s, 'Signal Routing/Mux', 'x', [420 50 425 290], 'Inputs', '3');
B(s, 'Math Operations/Gain', 'u_LQI = -K x', [480 155 550 185], 'Gain', '-sb.KL', 'Multiplication', 'Matrix(K*u)');
B(s, 'Math Operations/Bias', 'th - 1', [780 285 830 315], 'Bias', '-1');
B(s, 'Math Operations/Gain', '1 - th', [860 285 910 315], 'Gain', '-1');
B(s, 'Math Operations/Product', '(1 - th) u_LQI', [960 150 990 220]);
B(s, 'Discontinuities/Saturation', '0..1', [1080 170 1120 200], 'UpperLimit', '1', 'LowerLimit', '0');
B(s, 'Logic and Bit Operations/Compare To Constant', 'u_raw ≥ 1', [1080 250 1140 280], 'relop', '>=', 'const', '1');
B(s, 'Logic and Bit Operations/Compare To Constant', 'u_raw ≤ 0', [1080 310 1140 340], 'relop', '<=', 'const', '0');
B(s, 'Logic and Bit Operations/Logical Operator', 'nasycenie', [1180 260 1210 330], 'Operator', 'OR');
B(s, 'Signal Attributes/Data Type Conversion', 'na double', [1240 280 1290 310], 'OutDataTypeStr', 'double');
B(s, 'Discrete/Zero-Order Hold', 'co 1 s', [1330 280 1370 310], 'SampleTime', '1');
B(s, 'Math Operations/Math Function', 'eta = 1:(1 - th)', [960 285 1000 315], 'Operator', 'reciprocal');
m = new_sub(s, 'Model odniesienia', [260 420 400 560], {'Q', 'Tref', 'Tc_hat', 'Ts', 'z', 'reset'}, {'Tc_m', 'Ts_m', 'z_m'});
build_reference(m);
mask(m, 'Model odniesienia', ['Pakiet nominalny z regulatorem LQI, znane straty i otoczenie. W nasyceniu sterowania ' ...
    'integratory startują ze stanu obiektu, a adaptacja stoi.'], 'Model\nodniesienia\nx_m', [0.97 0.97 0.90]);
B(s, 'Math Operations/Sum', 'Tc_m - Tref', [460 420 490 460], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Sum', 'Ts_m - Tref', [460 480 490 520], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Signal Routing/Mux', 'x_m', [540 420 545 580], 'Inputs', '3');
B(s, 'Math Operations/Sum', 'x - x_m', [590 400 620 460], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '(PB)''', [660 415 710 445], 'Gain', 'sb.PB''', 'Multiplication', 'Matrix(K*u)');
B(s, 'Math Operations/Product', 'u_LQI·e''PB', [760 385 790 475], 'Inputs', '3');
B(s, 'Logic and Bit Operations/Compare To Constant', 'brak nasycenia', [560 620 620 650], 'relop', '==', 'const', '0');
B(s, 'Signal Attributes/Data Type Conversion', 'adaptacja 1:0', [660 620 710 650], 'OutDataTypeStr', 'double');
B(s, 'Math Operations/Gain', 'gam', [830 415 880 445], 'Gain', 'sb.gam');
B(s, 'Continuous/Integrator', 'th', [930 415 960 445], 'InitialCondition', '0', 'LimitOutput', 'on', 'ZeroCross', 'off', ...
    'UpperSaturationLimit', 'sb.th_max', 'LowerSaturationLimit', 'sb.th_min');
ports(s, {'Tc_hat', 40, 62; 'Ts', 40, 152; 'Tref', 40, 115; 'Q', 40, 420; 'u', 1430, 185; 'Tc_m', 1430, 700; 'eta', 1430, 380});
W = wire(s);
W('Tc_hat/1', 'e = Tc - Tref/1'); W('Tref/1', 'e = Tc - Tref/2'); W('Ts/1', 'Ts - Tref/1'); W('Tref/1', 'Ts - Tref/2');
W('e = Tc - Tref/1', 'x/1'); W('Ts - Tref/1', 'x/2'); W('e = Tc - Tref/1', 'Całkowanie/1'); W('Całkowanie/1', 'x/3');
W('x/1', 'u_LQI = -K x/1'); W('u_LQI = -K x/1', '(1 - th) u_LQI/1');
W('th - 1/1', '1 - th/1'); W('1 - th/1', '(1 - th) u_LQI/2'); W('1 - th/1', 'eta = 1:(1 - th)/1'); W('eta = 1:(1 - th)/1', 'eta/1');
W('(1 - th) u_LQI/1', '0..1/1'); W('0..1/1', 'u/1'); W('(1 - th) u_LQI/1', 'Całkowanie/2');
W('(1 - th) u_LQI/1', 'u_raw ≥ 1/1'); W('(1 - th) u_LQI/1', 'u_raw ≤ 0/1');
W('u_raw ≥ 1/1', 'nasycenie/1'); W('u_raw ≤ 0/1', 'nasycenie/2'); W('nasycenie/1', 'na double/1');
W('Q/1', 'Model odniesienia/1'); W('Tref/1', 'Model odniesienia/2'); W('Tc_hat/1', 'Model odniesienia/3'); W('Ts/1', 'Model odniesienia/4');
W('Całkowanie/1', 'Model odniesienia/5'); W('na double/1', 'co 1 s/1'); W('co 1 s/1', 'Model odniesienia/6');
W('Model odniesienia/1', 'Tc_m - Tref/1'); W('Tref/1', 'Tc_m - Tref/2'); W('Model odniesienia/2', 'Ts_m - Tref/1'); W('Tref/1', 'Ts_m - Tref/2');
W('Tc_m - Tref/1', 'x_m/1'); W('Ts_m - Tref/1', 'x_m/2'); W('Model odniesienia/3', 'x_m/3'); W('Model odniesienia/1', 'Tc_m/1');
W('x/1', 'x - x_m/1'); W('x_m/1', 'x - x_m/2'); W('x - x_m/1', '(PB)''/1');
W('u_LQI = -K x/1', 'u_LQI·e''PB/1'); W('(PB)''/1', 'u_LQI·e''PB/2'); W('u_LQI·e''PB/1', 'gam/1'); W('gam/1', 'th/1');
W('co 1 s/1', 'brak nasycenia/1'); W('brak nasycenia/1', 'adaptacja 1:0/1'); W('adaptacja 1:0/1', 'u_LQI·e''PB/3'); W('th/1', 'th - 1/1');
end

function build_reference(s)
pk = new_sub(s, 'Pakiet nominalny', [420 60 560 180], {'u', 'Q', 'Tc0', 'Ts0', 'reset'}, {'Tc', 'Ts'});
build_plant(pk, true);
mask(pk, 'Pakiet nominalny', 'Równania pakietu dla sprawności chłodzenia 1.', 'Pakiet\nnominalny', [1.0 0.93 0.85]);
B(s, 'Math Operations/Sum', 'e_m', [660 60 690 100], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Sum', 'Ts_m - Tref', [660 130 690 170], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Continuous/Integrator', 'z_m ', [760 220 800 270], 'InitialConditionSource', 'external', 'ExternalReset', 'level');
B(s, 'Signal Routing/Mux', 'x_m', [860 60 865 260], 'Inputs', '3');
B(s, 'Math Operations/Gain', '-K x_m', [200 65 270 95], 'Gain', '-sb.KL', 'Multiplication', 'Matrix(K*u)');
B(s, 'Discontinuities/Saturation', '0..1', [320 65 360 95], 'UpperLimit', '1', 'LowerLimit', '0');
ports(s, {'Q', 40, 130; 'Tc_hat', 40, 160; 'Ts', 40, 190; 'reset', 40, 250; 'z', 40, 300; 'Tref', 40, 350; ...
    'Tc_m', 960, 40; 'Ts_m', 960, 320; 'z_m', 960, 370});
W = wire(s);
W('-K x_m/1', '0..1/1'); W('0..1/1', 'Pakiet nominalny/1'); W('Q/1', 'Pakiet nominalny/2');
W('Tc_hat/1', 'Pakiet nominalny/3'); W('Ts/1', 'Pakiet nominalny/4'); W('reset/1', 'Pakiet nominalny/5');
W('Pakiet nominalny/1', 'e_m/1'); W('Tref/1', 'e_m/2'); W('Pakiet nominalny/2', 'Ts_m - Tref/1'); W('Tref/1', 'Ts_m - Tref/2');
W('e_m/1', 'z_m /1'); W('reset/1', 'z_m /2'); W('z/1', 'z_m /3');
W('e_m/1', 'x_m/1'); W('Ts_m - Tref/1', 'x_m/2'); W('z_m /1', 'x_m/3'); W('x_m/1', '-K x_m/1');
W('Pakiet nominalny/1', 'Tc_m/1'); W('Pakiet nominalny/2', 'Ts_m/1'); W('z_m /1', 'z_m/1');
end

%% Dwuwęzłowy model cieplny, w modelu odniesienia z resetem stanu
function build_plant(s, with_reset)
opt = {'InitialCondition', 'sb.T0'};
if with_reset, opt = {'InitialConditionSource', 'external', 'ExternalReset', 'level'}; end
B(s, 'Math Operations/Sum', 'Tc - Ts', [560 180 590 230], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Gcs', [630 190 680 220], 'Gain', 'P.Gcs');
B(s, 'Math Operations/Sum', 'Q - q_cs', [190 60 220 110], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:Cc', [280 70 330 100], 'Gain', '1/P.Cc');
B(s, 'Continuous/Integrator', 'Tc [°C]', [400 62 440 108], opt{:});
B(s, 'Math Operations/Bias', 'Ts - Ta', [560 300 610 330], 'Bias', '-sb.Ta');
B(s, 'Math Operations/Gain', 'Gamb', [650 300 700 330], 'Gain', 'P.Gamb');
B(s, 'Math Operations/Sum', 'bilans powierzchni', [190 260 220 340], 'Inputs', '+--', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:Cs', [280 285 330 315], 'Gain', '1/P.Cs');
B(s, 'Continuous/Integrator', 'Ts [°C]', [400 277 440 323], opt{:});
B(s, 'Math Operations/Bias', 'rho = Ts - Tchill', [560 400 610 430], 'Bias', '-P.T_chill');
B(s, 'Math Operations/Gain', 'Gcool', [650 400 700 430], 'Gain', 'P.Gcool');
B(s, 'Discontinuities/Saturation', '0..6,5 kW', [740 400 780 430], 'UpperLimit', 'P.Qcool_max', 'LowerLimit', '0');
if with_reset
    B(s, 'Math Operations/Product', 'Qchl', [840 390 870 460], 'Inputs', '2');
    ports(s, {'Q', 60, 72; 'Tc0', 280, 150; 'Ts0', 280, 370; 'reset', 280, 210; 'u', 740, 480; 'Tc', 960, 85; 'Ts', 960, 270});
else
    B(s, 'Math Operations/Product', 'Qchl', [840 390 870 510], 'Inputs', '3');
    ports(s, {'Q', 60, 72; 'u', 740, 470; 'theta', 740, 520; 'Tc', 960, 85; 'Ts', 960, 270});
end
W = wire(s);
W('Q/1', 'Q - q_cs/1'); W('Gcs/1', 'Q - q_cs/2'); W('Q - q_cs/1', '1:Cc/1'); W('1:Cc/1', 'Tc [°C]/1');
W('Tc [°C]/1', 'Tc - Ts/1'); W('Ts [°C]/1', 'Tc - Ts/2'); W('Tc - Ts/1', 'Gcs/1');
W('Gcs/1', 'bilans powierzchni/1'); W('Gamb/1', 'bilans powierzchni/2'); W('Qchl/1', 'bilans powierzchni/3');
W('bilans powierzchni/1', '1:Cs/1'); W('1:Cs/1', 'Ts [°C]/1');
W('Ts [°C]/1', 'Ts - Ta/1'); W('Ts - Ta/1', 'Gamb/1');
W('Ts [°C]/1', 'rho = Ts - Tchill/1'); W('rho = Ts - Tchill/1', 'Gcool/1'); W('Gcool/1', '0..6,5 kW/1');
W('0..6,5 kW/1', 'Qchl/1'); W('u/1', 'Qchl/2');
if with_reset
    W('reset/1', 'Tc [°C]/2'); W('Tc0/1', 'Tc [°C]/3'); W('reset/1', 'Ts [°C]/2'); W('Ts0/1', 'Ts [°C]/3');
else
    W('theta/1', 'Qchl/3');
end
W('Tc [°C]/1', 'Tc/1'); W('Ts [°C]/1', 'Ts/1');
end

%% Obserwator temperatury rdzenia
function build_observer(s)
B(s, 'Math Operations/Sum', 'Tc_hat - Ts', [150 160 180 210], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Gcs', [230 170 280 200], 'Gain', 'P.Gcs');
B(s, 'Math Operations/Sum', 'Q - q_cs', [340 60 370 110], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:Cc', [420 70 470 100], 'Gain', '1/P.Cc');
B(s, 'Continuous/Integrator', 'Tc_hat [°C]', [520 70 550 100], 'InitialCondition', 'sb.T0');
ports(s, {'Q', 60, 72; 'Ts', 60, 198; 'Tc_hat', 640, 85});
W = wire(s);
W('Q/1', 'Q - q_cs/1'); W('Gcs/1', 'Q - q_cs/2'); W('Q - q_cs/1', '1:Cc/1'); W('1:Cc/1', 'Tc_hat [°C]/1');
W('Tc_hat [°C]/1', 'Tc_hat - Ts/1'); W('Ts/1', 'Tc_hat - Ts/2'); W('Tc_hat - Ts/1', 'Gcs/1'); W('Tc_hat [°C]/1', 'Tc_hat/1');
end

%% Wskaźniki jakości od 20. do 90. minuty
function build_metrics(s)
B(s, 'Math Operations/Sum', 'e', [120 60 150 110], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Sources/Pulse Generator', 'okno 20 do 90 min', [120 170 160 200], 'PulseType', 'Time based', 'Period', '1e6', ...
    'PulseWidth', '100*4200/1e6', 'PhaseDelay', '1200', 'Amplitude', '1');
B(s, 'Math Operations/Product', 'e w oknie', [230 70 260 130]);
B(s, 'Math Operations/Math Function', 'e²', [320 85 360 115], 'Operator', 'square');
B(s, 'Continuous/Integrator', 'całka e²', [410 85 440 115], 'InitialCondition', '0');
B(s, 'Math Operations/Gain', '1:4200 s', [490 85 540 115], 'Gain', '1/4200');
B(s, 'Math Operations/Sqrt', 'pierwiastek', [590 85 630 115]);
B(s, 'Math Operations/Abs', '|e|', [320 200 360 230]);
B(s, 'Math Operations/MinMax', 'maksimum', [440 200 470 260], 'Function', 'max', 'Inputs', '2');
B(s, 'Discrete/Memory', 'poprzednie', [440 300 480 330], 'InitialCondition', '0');
ports(s, {'Tc', 40, 72; 'Tref', 40, 98; 'rms', 720, 100; 'max', 720, 230});
W = wire(s);
W('Tc/1', 'e/1'); W('Tref/1', 'e/2'); W('e/1', 'e w oknie/1'); W('okno 20 do 90 min/1', 'e w oknie/2');
W('e w oknie/1', 'e²/1'); W('e²/1', 'całka e²/1'); W('całka e²/1', '1:4200 s/1'); W('1:4200 s/1', 'pierwiastek/1'); W('pierwiastek/1', 'rms/1');
W('e w oknie/1', '|e|/1'); W('|e|/1', 'maksimum/1'); W('poprzednie/1', 'maksimum/2'); W('maksimum/1', 'poprzednie/1'); W('maksimum/1', 'max/1');
end

%% Całkowanie z anti-windupem: wstrzymane, gdy pogłębiałoby nasycenie.
% Decyzja zapada co 1 s, tak jak w regulatorze cyfrowym.
function add_antiwindup(parent, name, pos)
s = new_sub(parent, name, pos, {'e', 'u_raw'}, {'z'});
rel = {'u_raw ≥ 1', '>=', '1'; 'e > 0', '>', '0'; 'u_raw ≤ 0', '<=', '0'; 'e < 0', '<', '0'};
for k = 1:4
    B(s, 'Logic and Bit Operations/Compare To Constant', rel{k, 1}, [140 90+60*k 200 120+60*k], 'relop', rel{k, 2}, 'const', rel{k, 3});
end
B(s, 'Logic and Bit Operations/Logical Operator', 'górne', [260 160 290 230], 'Operator', 'AND');
B(s, 'Logic and Bit Operations/Logical Operator', 'dolne', [260 280 290 350], 'Operator', 'AND');
B(s, 'Logic and Bit Operations/Logical Operator', 'całkuj', [350 200 380 310], 'Operator', 'NOR');
B(s, 'Signal Attributes/Data Type Conversion', 'na double', [420 240 470 270], 'OutDataTypeStr', 'double');
B(s, 'Discrete/Zero-Order Hold', 'co 1 s', [510 240 550 270], 'SampleTime', '1');
B(s, 'Math Operations/Product', 'e·całkuj', [600 50 630 110]);
B(s, 'Continuous/Integrator', 'z ', [680 65 710 95], 'InitialCondition', '0');
ports(s, {'e', 40, 65; 'u_raw', 40, 165; 'z', 770, 80});
W = wire(s);
W('e/1', 'e·całkuj/1'); W('u_raw/1', 'u_raw ≥ 1/1'); W('e/1', 'e > 0/1'); W('u_raw/1', 'u_raw ≤ 0/1'); W('e/1', 'e < 0/1');
W('u_raw ≥ 1/1', 'górne/1'); W('e > 0/1', 'górne/2'); W('u_raw ≤ 0/1', 'dolne/1'); W('e < 0/1', 'dolne/2');
W('górne/1', 'całkuj/1'); W('dolne/1', 'całkuj/2'); W('całkuj/1', 'na double/1'); W('na double/1', 'co 1 s/1'); W('co 1 s/1', 'e·całkuj/2');
W('e·całkuj/1', 'z /1'); W('z /1', 'z/1');
mask(s, 'Całkowanie z anti-windupem', 'dz/dt = e. Całkowanie jest wstrzymane, gdy u_raw ≥ 1 i e > 0 albo u_raw ≤ 0 i e < 0.', ...
    '∫\nanti-windup', [0.97 0.97 0.90]);
end
