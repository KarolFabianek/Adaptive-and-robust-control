function model = build_soh_blocks(model)
%BUILD_SOH_BLOCKS  Pętla SOH przez 10 lat eksploatacji ze standardowych bloków.
%
%   build_soh_blocks() zapisuje model simulink/btms_10_lat.slx.
%
%   Krok modelu to jeden miesiąc. Podsystemy: kalendarz, obciążenie miesiąca
%   (tablice), starzenie, pomiar pojemności, estymator RLS, trajektoria
%   odniesienia, regulator PI poziomu ochrony, parametry ładowania i ocena
%   wymagań. Model nie zawiera bloków MATLAB Function.
%   Parametry: soh_blocks_params(strategia, klimat, starzenie, błąd czujnika).
if nargin < 1, model = 'btms_10_lat'; end
here = fileparts(mfilename('fullpath'));
load_system('simulink');
if bdIsLoaded(model), close_system(model, 0); end
f = fullfile(here, [model '.slx']);
if exist(f, 'file'), delete(f); end
new_system(model);
set_param(model, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', '1', 'StopTime', 'sh.n - 1', ...
    'SaveOutput', 'off', 'SaveTime', 'off', 'SignalLogging', 'off', 'ReturnWorkspaceOutputs', 'on');
set_param(model, 'InitFcn', sprintf(['if ~(exist(''P'', ''var'') && exist(''sh'', ''var'') && isfield(sh, ''noise''))\n' ...
    '    addpath(fileparts(get_param(bdroot, ''FileName'')));\n    soh_blocks_params(''LIFE_PRO'', ''dubaj'');\nend']));

%% Podsystemy
k1 = new_sub(model, 'Kalendarz', [0 120 110 220], {}, {'miesiąc', 't [lata]'});
build_calendar(k1);
k2 = new_sub(model, 'Obciążenie miesiąca', [360 100 500 260], {'miesiąc', 'lambda', 'SOH'}, {'S_cal', 'S_cyc', 'S_pl', 'E', 'Tmax'});
build_load(k2);
k3 = new_sub(model, 'Starzenie', [575 70 715 180], {'S_cal', 'S_cyc', 'S_pl'}, {'SOH', 'Q_cal', 'Q_cyc', 'Q_pl'});
build_aging(k3);
k4 = new_sub(model, 'Pomiar pojemności', [850 56 980 116], {'SOH'}, {'SOH_meas'});
build_measurement(k4);
k5 = new_sub(model, 'Estymator RLS', [1080 61 1210 161], {'SOH_meas', 't'}, {'SOH_hat', 'dSOH'});
build_rls(k5);
k6 = new_sub(model, 'Trajektoria odniesienia', [850 330 980 390], {'t'}, {'SOH_ref'});
build_reference(k6);
k7 = new_sub(model, 'Regulator PI poziomu ochrony', [1080 320 1210 420], {'SOH_ref', 'SOH_hat'}, {'lambda'});
build_pi(k7);
k8 = new_sub(model, 'Parametry ładowania', [330 480 490 600], {'lambda'}, {'SOC_AC', 'I_cap', 'T_park', 'Tref'});
build_charging(k8);
k9 = new_sub(model, 'Ocena wymagań', [850 480 990 640], {'SOH', 'Q_pl', 'Tmax', 'E'}, {'SOH_10', 'lata_80', 'Tc_max', 'E_rok', 'W'});
build_requirements(k9);

mask(k1, 'Kalendarz', 'Miesiąc roku od 1 do 12 i czas eksploatacji w latach.', 'Kalendarz', [1.0 0.97 0.80]);
mask(k2, 'Obciążenie miesiąca', ['Stres starzenia, energia i najwyższa Tc w funkcji miesiąca, poziomu ochrony i SOH. ' ...
    'Tablice liczy model doby simulate_day.'], 'Obciążenie\nmiesiąca\n(tablice 3-D)', [1.0 0.93 0.85]);
mask(k3, 'Starzenie', 'Q_cal = k t^0,75, Q_cyc = k FEC^0,5, litowanie sumuje się wprost. SOH = 1 - suma strat.', 'Starzenie\nbaterii', [0.98 0.90 0.90]);
mask(k4, 'Pomiar pojemności', 'SOH (1 + błąd czujnika prądu) + szum pomiaru.', 'Pomiar\npojemności', [0.95 0.95 0.95]);
mask(k5, 'Estymator RLS', 'Model SOH(t) = th1 + th2 t, zapominanie 0,85.', 'Estymator\nRLS', [0.93 0.90 1.0]);
mask(k6, 'Trajektoria odniesienia', 'SOH_ref = 1 - 0,18 (t/10)^0,65.', 'SOH_ref(t)', [1.0 0.97 0.80]);
mask(k7, 'Regulator PI poziomu ochrony', 'lambda = sat(lambda0 + Kp e + Ki suma e), anti-windup.', 'PI\nanti-windup', [0.88 0.96 0.90]);
mask(k8, 'Parametry ładowania', 'Poziom ochrony zmienia docelowy SOC, prąd DC i progi chłodzenia.', 'Parametry\nładowania', [0.86 0.93 1.0]);
mask(k9, 'Ocena wymagań', 'W = 1, gdy SOH ≥ 80%, straty z litowania < 0,05 p.p. i Tc < 40°C.', 'Ocena\nwymagań', [0.90 0.97 0.90]);

%% Połączenia
W = wire(model);
B(model, 'Discrete/Unit Delay', 'lambda z poprzedniego miesiąca', [1330 180 1365 214], 'InitialCondition', 'sh.lambda0', 'SampleTime', '1');
B(model, 'Discrete/Unit Delay', 'SOH z poprzedniego miesiąca', [745 230 780 264], 'InitialCondition', '1', 'SampleTime', '1');
B(model, 'Sources/Constant', 'pętla włączona', [1080 470 1130 500], 'Value', 'sh.adaptive');
B(model, 'Sources/Constant', 'lambda stała', [1080 530 1130 560], 'Value', 'sh.lambda0');
B(model, 'Signal Routing/Switch', 'Wybór', [1260 350 1290 430], 'Criteria', 'u2 > Threshold', 'Threshold', '0.5');
W('Starzenie/1', 'Pomiar pojemności/1'); W('Pomiar pojemności/1', 'Estymator RLS/1');
W('Trajektoria odniesienia/1', 'Regulator PI poziomu ochrony/1');
W('Regulator PI poziomu ochrony/1', 'Wybór/1'); W('pętla włączona/1', 'Wybór/2'); W('lambda stała/1', 'Wybór/3');
W('Starzenie/1', 'SOH z poprzedniego miesiąca/1'); W('Obciążenie miesiąca/1', 'Starzenie/1');
W('Obciążenie miesiąca/2', 'Starzenie/2'); W('Obciążenie miesiąca/3', 'Starzenie/3');
tag_out(model, 'Kalendarz', {'mies', 't'});
tag_in(model, 'Obciążenie miesiąca', {'mies', 'lambda_z', 'SOH_z'});
tag_out(model, 'Obciążenie miesiąca', {'-', '-', '-', 'E', 'Tmax'});
tag_out(model, 'Starzenie', {'-', 'Q_cal', 'Q_cyc', 'Q_pl'});
tag_out(model, 'SOH z poprzedniego miesiąca', {'SOH_z'});
tag_out(model, 'lambda z poprzedniego miesiąca', {'lambda_z'});
tag_in(model, 'Estymator RLS', {'', 't'}); tag_out(model, 'Estymator RLS', {'SOH_hat', 'dSOH'});
tag_in(model, 'Trajektoria odniesienia', {'t'});
tag_in(model, 'Regulator PI poziomu ochrony', {'', 'SOH_hat'});
B(model, 'Signal Routing/Goto', 'Goto SOH', [850 12 910 28], 'GotoTag', 'SOH', 'ShowName', 'off'); W('Starzenie/1', 'Goto SOH/1');
B(model, 'Signal Routing/Goto', 'Goto SOH_ref', [1080 270 1140 286], 'GotoTag', 'SOH_ref', 'ShowName', 'off'); W('Trajektoria odniesienia/1', 'Goto SOH_ref/1');
B(model, 'Signal Routing/Goto', 'Goto lambda', [1330 382 1390 398], 'GotoTag', 'lambda', 'ShowName', 'off'); W('Wybór/1', 'Goto lambda/1');
W('Wybór/1', 'lambda z poprzedniego miesiąca/1');
tag_in(model, 'Parametry ładowania', {'lambda'});
tag_in(model, 'Ocena wymagań', {'SOH', 'Q_pl', 'Tmax', 'E'});
D = {'Docelowy SOC AC [%]', 'Prąd DC [A]', 'Próg chłodzenia na postoju [°C]', 'Tref w jeździe [°C]'};
for k = 1:4
    B(model, 'Sinks/Display', D{k}, [560 395 + 65*k 670 423 + 65*k], 'Format', 'short');
    W(sprintf('Parametry ładowania/%d', k), [D{k} '/1']);
end
D = {'SOH na końcu [%]', 'Lata z SOH ≥ 80%', 'Tc,max w pracy [°C]', 'Energia [kWh na rok]', 'Wymagania spełnione (1 = tak)'};
for k = 1:5
    B(model, 'Sinks/Display', D{k}, [1080 540 + 62*k 1200 568 + 62*k], 'Format', 'short');
    W(sprintf('Ocena wymagań/%d', k), [D{k} '/1']);
end
B(model, 'Sinks/Scope', 'SOH i trajektoria', [1560 70 1590 140], 'NumInputPorts', '3'); tag_in(model, 'SOH i trajektoria', {'SOH', 'SOH_hat', 'SOH_ref'});
B(model, 'Sinks/Scope', 'Poziom ochrony', [1560 200 1590 230]); tag_in(model, 'Poziom ochrony', {'lambda'});
logs = {'t', 'SOH', 'SOH_hat', 'lambda', 'Q_cal', 'Q_cyc', 'Q_pl', 'E', 'Tmax', 'dSOH'};
for k = 1:numel(logs)
    y = 60 + 55*(k-1);
    B(model, 'Sinks/To Workspace', ['log_' logs{k}], [1760 y 1830 y+26], 'VariableName', ['log_' logs{k}], 'SaveFormat', 'Array');
    tag_in(model, ['log_' logs{k}], logs(k));
end
note(model, ['Pętla SOH przez 10 lat, krok 1 miesiąc (E25). Model ze standardowych bloków, bez MATLAB Function.' newline ...
    'Wybór: soh_blocks_params(strategia, klimat, mnożnik_starzenia, błąd_czujnika_prądu), potem Run.' newline ...
    'Porównanie ze skryptem MATLAB: run_soh_blocks' newline ...
    'Karol Fabianek, Paweł Fortuna. Sterowanie adaptacyjne i odporne, Politechnika Opolska'], [40 800 900 880]);
save_system(model, f);
close_system(model, 0);
fprintf('   model pętli SOH zapisany: %s\n', f);
end

%% Kalendarz
function build_calendar(s)
B(s, 'Sources/Digital Clock', 'numer kroku', [40 60 90 90], 'SampleTime', '1');
B(s, 'Math Operations/Bias', '+1', [140 60 180 90], 'Bias', '1');
B(s, 'Math Operations/Gain', '1:12', [240 60 290 90], 'Gain', '1/12');
B(s, 'Sources/Constant', '12', [140 170 170 190], 'Value', '12');
B(s, 'Math Operations/Math Function', 'reszta z 12', [240 135 280 185], 'Operator', 'mod');
B(s, 'Math Operations/Bias', '+1 ', [330 145 370 175], 'Bias', '1');
ports(s, {'t [lata]', 440, 75; 'miesiąc', 440, 160});
W = wire(s);
W('numer kroku/1', '+1/1'); W('+1/1', '1:12/1'); W('1:12/1', 't [lata]/1');
W('numer kroku/1', 'reszta z 12/1'); W('12/1', 'reszta z 12/2'); W('reszta z 12/1', '+1 /1'); W('+1 /1', 'miesiąc/1');
end

%% Obciążenie miesiąca: pięć tablic 3-D
function build_load(s)
N = {'S_cal', 'stres kalendarzowy [dni]'; 'S_cyc', 'stres cykliczny [cykle]'; 'S_pl', 'litowanie'; 'E', 'energia [kWh]'; 'Tmax', 'Tc,max [°C]'};
tab = {'sh.S_cal', 'sh.S_cyc', 'sh.S_pl', 'sh.E', 'sh.T'};
ports(s, {'miesiąc', 40, 60; 'lambda', 40, 110; 'SOH', 40, 160});
W = wire(s);
for k = 1:5
    y = 40 + 100*(k-1);
    B(s, 'Lookup Tables/n-D Lookup Table', N{k, 2}, [260 y 340 y+70], 'NumberOfTableDimensions', '3', ...
        'BreakpointsForDimension1', '1:12', 'BreakpointsForDimension2', 'sh.lam_bp', 'BreakpointsForDimension3', 'sh.soh_bp', ...
        'Table', tab{k}, 'InterpMethod', 'Linear point-slope', 'ExtrapMethod', 'Linear');
    set_param([s '/' N{k, 1}], 'Position', [440 y+28 470 y+42]);
    W('miesiąc/1', [N{k, 2} '/1']); W('lambda/1', [N{k, 2} '/2']); W('SOH/1', [N{k, 2} '/3']); W([N{k, 2} '/1'], [N{k, 1} '/1']);
end
end

%% Starzenie: sumatory stresu i prawa potęgowe
function build_aging(s)
R = {'S_cal', 'dni zastępcze', 'P.z_cal', 'P.k_cal*sh.age', 'Q_cal'; 'S_cyc', 'cykle zastępcze', 'P.z_cyc', 'P.k_cyc*sh.age', 'Q_cyc'};
W = wire(s);
for k = 1:2
    y = 50 + 130*(k-1);
    accumulator(s, R{k, 2}, [140 y], '1');
    B(s, 'Sources/Constant', ['wykładnik ' R{k, 5}], [330 y+45 380 y+70], 'Value', R{k, 3});
    B(s, 'Math Operations/Math Function', ['potęga ' R{k, 5}], [430 y-5 470 y+45], 'Operator', 'pow');
    B(s, 'Math Operations/Gain', ['k ' R{k, 5}], [530 y+5 590 y+35], 'Gain', R{k, 4});
    set_param([s '/' R{k, 1}], 'Position', [40 y-2 70 y+12]); set_param([s '/' R{k, 5}], 'Position', [860 y+13 890 y+27]);
    W([R{k, 1} '/1'], [R{k, 2} '/1']); W([R{k, 2} '/1'], ['potęga ' R{k, 5} '/1']); W(['wykładnik ' R{k, 5} '/1'], ['potęga ' R{k, 5} '/2']);
    W(['potęga ' R{k, 5} '/1'], ['k ' R{k, 5} '/1']); W(['k ' R{k, 5} '/1'], [R{k, 5} '/1']);
end
accumulator(s, 'suma litowania', [140 310], '1');
B(s, 'Sources/Constant', 'nowa bateria', [640 380 680 400], 'Value', '1');
B(s, 'Math Operations/Sum', '1 - straty', [730 330 760 410], 'Inputs', '---+', 'IconShape', 'rectangular');
B(s, 'Discontinuities/Saturation', '0,3..1', [800 355 840 385], 'UpperLimit', '1', 'LowerLimit', '0.3');
ports(s, {'S_pl', 40, 315; 'Q_pl', 860, 325; 'SOH', 900, 370});
W('S_pl/1', 'suma litowania/1'); W('suma litowania/1', 'Q_pl/1');
W('k Q_cal/1', '1 - straty/1'); W('k Q_cyc/1', '1 - straty/2'); W('suma litowania/1', '1 - straty/3'); W('nowa bateria/1', '1 - straty/4');
W('1 - straty/1', '0,3..1/1'); W('0,3..1/1', 'SOH/1');
end

function build_measurement(s)
B(s, 'Math Operations/Gain', '1 + błąd czujnika', [140 60 220 90], 'Gain', '1 + sh.bias');
B(s, 'Sources/From Workspace', 'szum pomiaru', [140 140 220 170], 'VariableName', 'sh.noise', 'SampleTime', '1', ...
    'Interpolate', 'off', 'OutputAfterFinalValue', 'Holding final value');
B(s, 'Math Operations/Sum', 'pomiar', [300 65 330 165], 'Inputs', '++', 'IconShape', 'rectangular');
ports(s, {'SOH', 40, 75; 'SOH_meas', 420, 115});
W = wire(s);
W('SOH/1', '1 + błąd czujnika/1'); W('1 + błąd czujnika/1', 'pomiar/1'); W('szum pomiaru/1', 'pomiar/2'); W('pomiar/1', 'SOH_meas/1');
end

%% RLS z zapominaniem: th += K (y - fi'th), R = (R - K fi'R)/0,85
function build_rls(s)
B(s, 'Sources/Constant', '1', [100 90 130 110], 'Value', '1');
B(s, 'Signal Routing/Mux', '[1, t]', [180 80 185 150], 'Inputs', '2');
B(s, 'Math Operations/Reshape', 'fi', [220 100 260 130], 'OutputDimensionality', 'Column vector (2-D)');
B(s, 'Discrete/Unit Delay', 'R', [330 290 365 324], 'InitialCondition', '0.01*eye(2)', 'SampleTime', '1');
B(s, 'Math Operations/Product', 'R fi', [420 230 450 290], 'Multiplication', 'Matrix(*)');
B(s, 'Math Operations/Dot Product', 'fi''R fi', [500 180 530 220]);
B(s, 'Math Operations/Bias', '+ zapominanie', [570 185 620 215], 'Bias', 'P.rls_lambda');
B(s, 'Math Operations/Product', 'K', [670 220 700 280], 'Inputs', '*/');
B(s, 'Math Operations/Math Function', '(R fi)''', [580 320 620 350], 'Operator', 'transpose');
B(s, 'Math Operations/Product', 'K fi''R', [760 290 790 350], 'Multiplication', 'Matrix(*)');
B(s, 'Math Operations/Sum', 'R - K fi''R', [850 270 880 340], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:zapominanie', [930 290 1000 320], 'Gain', '1/P.rls_lambda');
B(s, 'Discrete/Unit Delay', 'th', [330 440 365 474], 'InitialCondition', '[1; 0]', 'SampleTime', '1');
B(s, 'Math Operations/Dot Product', 'fi''th', [500 410 530 450]);
B(s, 'Math Operations/Sum', 'błąd predykcji', [600 400 630 450], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Product', 'K błąd', [760 390 790 450]);
B(s, 'Math Operations/Sum', 'th nowe', [850 410 880 480], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Dot Product', 'fi''th nowe', [1000 130 1030 170]);
B(s, 'Signal Routing/Demux', 'th1, th2', [1000 470 1005 520], 'Outputs', '2');
B(s, 'Sinks/Terminator', 'koniec', [1040 475 1055 490], 'ShowName', 'off');
ports(s, {'t', 40, 135; 'SOH_meas', 40, 415; 'SOH_hat', 1100, 150; 'dSOH', 1100, 508});
W = wire(s);
W('1/1', '[1, t]/1'); W('t/1', '[1, t]/2'); W('[1, t]/1', 'fi/1');
W('R/1', 'R fi/1'); W('fi/1', 'R fi/2'); W('fi/1', 'fi''R fi/1'); W('R fi/1', 'fi''R fi/2'); W('fi''R fi/1', '+ zapominanie/1');
W('R fi/1', 'K/1'); W('+ zapominanie/1', 'K/2'); W('R fi/1', '(R fi)''/1'); W('K/1', 'K fi''R/1'); W('(R fi)''/1', 'K fi''R/2');
W('R/1', 'R - K fi''R/1'); W('K fi''R/1', 'R - K fi''R/2'); W('R - K fi''R/1', '1:zapominanie/1'); W('1:zapominanie/1', 'R/1');
W('fi/1', 'fi''th/1'); W('th/1', 'fi''th/2'); W('SOH_meas/1', 'błąd predykcji/1'); W('fi''th/1', 'błąd predykcji/2');
W('K/1', 'K błąd/1'); W('błąd predykcji/1', 'K błąd/2'); W('K błąd/1', 'th nowe/1'); W('th/1', 'th nowe/2'); W('th nowe/1', 'th/1');
W('fi/1', 'fi''th nowe/1'); W('th nowe/1', 'fi''th nowe/2'); W('fi''th nowe/1', 'SOH_hat/1');
W('th nowe/1', 'th1, th2/1'); W('th1, th2/1', 'koniec/1'); W('th1, th2/2', 'dSOH/1');
end

function build_reference(s)
B(s, 'Math Operations/Gain', 't:10 lat', [120 60 180 90], 'Gain', '1/P.years');
B(s, 'Sources/Constant', '0,65', [120 130 170 150], 'Value', '0.65');
B(s, 'Math Operations/Math Function', 'potęga', [240 65 280 115], 'Operator', 'pow');
B(s, 'Math Operations/Gain', '-(1 - cel)', [340 75 410 105], 'Gain', '-(1 - P.SOH_target_10y)');
B(s, 'Math Operations/Bias', '1 + ', [470 75 510 105], 'Bias', '1');
ports(s, {'t', 40, 75; 'SOH_ref', 580, 90});
W = wire(s);
W('t/1', 't:10 lat/1'); W('t:10 lat/1', 'potęga/1'); W('0,65/1', 'potęga/2'); W('potęga/1', '-(1 - cel)/1'); W('-(1 - cel)/1', '1 + /1'); W('1 + /1', 'SOH_ref/1');
end

%% Regulator PI z anti-windupem
function build_pi(s)
B(s, 'Math Operations/Sum', 'e = SOH_ref - SOH_hat', [120 50 150 110], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Kp', [560 45 610 75], 'Gain', 'P.Kp_lam');
B(s, 'Discrete/Unit Delay', 'suma e', [330 330 365 364], 'InitialCondition', '0', 'SampleTime', '1');
B(s, 'Math Operations/Sum', 'suma + e', [250 170 280 220], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Ki próbne', [330 180 380 210], 'Gain', 'P.Ki_lam');
B(s, 'Math Operations/Gain', 'Kp próbne', [330 120 380 150], 'Gain', 'P.Kp_lam');
B(s, 'Math Operations/Sum', 'lambda próbna', [430 125 460 215], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Bias', '+ lambda0', [490 155 540 185], 'Bias', 'P.lambda0');
rel = {'lambda > 1', '>', '1'; 'e > 0', '>', '0'; 'lambda < 0', '<', '0'; 'e < 0', '<', '0'};
for k = 1:4
    B(s, 'Logic and Bit Operations/Compare To Constant', rel{k, 1}, [590 95+55*k 650 120+55*k], 'relop', rel{k, 2}, 'const', rel{k, 3});
end
B(s, 'Logic and Bit Operations/Logical Operator', 'górne', [700 155 730 215], 'Operator', 'AND');
B(s, 'Logic and Bit Operations/Logical Operator', 'dolne', [700 265 730 325], 'Operator', 'AND');
B(s, 'Logic and Bit Operations/Logical Operator', 'całkuj', [780 200 810 290], 'Operator', 'NOR');
B(s, 'Signal Attributes/Data Type Conversion', 'na double', [840 230 890 260], 'OutDataTypeStr', 'double');
B(s, 'Math Operations/Product', 'e·całkuj', [930 210 960 260]);
B(s, 'Math Operations/Sum', 'suma e nowa', [1010 220 1040 290], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'Ki', [1090 240 1140 270], 'Gain', 'P.Ki_lam');
B(s, 'Math Operations/Sum', 'P + I', [1190 50 1220 270], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Bias', '+ lambda0 ', [1250 145 1300 175], 'Bias', 'P.lambda0');
B(s, 'Discontinuities/Saturation', '0..1', [1330 145 1370 175], 'UpperLimit', '1', 'LowerLimit', '0');
ports(s, {'SOH_ref', 40, 62; 'SOH_hat', 40, 98; 'lambda', 1420, 160});
W = wire(s); e = 'e = SOH_ref - SOH_hat/1';
W('SOH_ref/1', 'e = SOH_ref - SOH_hat/1'); W('SOH_hat/1', 'e = SOH_ref - SOH_hat/2');
W(e, 'Kp/1'); W('Kp/1', 'P + I/1'); W(e, 'Kp próbne/1'); W(e, 'suma + e/1'); W('suma e/1', 'suma + e/2');
W('suma + e/1', 'Ki próbne/1'); W('Kp próbne/1', 'lambda próbna/1'); W('Ki próbne/1', 'lambda próbna/2'); W('lambda próbna/1', '+ lambda0/1');
W('+ lambda0/1', 'lambda > 1/1'); W(e, 'e > 0/1'); W('+ lambda0/1', 'lambda < 0/1'); W(e, 'e < 0/1');
W('lambda > 1/1', 'górne/1'); W('e > 0/1', 'górne/2'); W('lambda < 0/1', 'dolne/1'); W('e < 0/1', 'dolne/2');
W('górne/1', 'całkuj/1'); W('dolne/1', 'całkuj/2'); W('całkuj/1', 'na double/1'); W(e, 'e·całkuj/1'); W('na double/1', 'e·całkuj/2');
W('e·całkuj/1', 'suma e nowa/1'); W('suma e/1', 'suma e nowa/2'); W('suma e nowa/1', 'suma e/1'); W('suma e nowa/1', 'Ki/1');
W('Ki/1', 'P + I/2'); W('P + I/1', '+ lambda0 /1'); W('+ lambda0 /1', '0..1/1'); W('0..1/1', 'lambda/1');
end

%% Parametry ładowania w funkcji lambda, dla strategii bez pętli SOC z konfiguracji
function build_charging(s)
R = {'SOC_AC', '-20*sh.adaptive', '85*sh.adaptive + 100*sh.soc_ac0*(1 - sh.adaptive)'; 'T_park', '-10', '32'; 'Tref', '-10', '32'};
W = wire(s);
for k = 1:3
    y = 40 + 80*(k-1);
    B(s, 'Math Operations/Gain', ['nachylenie ' R{k, 1}], [160 y 230 y+30], 'Gain', R{k, 2});
    B(s, 'Math Operations/Bias', ['wartość dla 0, ' R{k, 1}], [300 y 370 y+30], 'Bias', R{k, 3});
    set_param([s '/' R{k, 1}], 'Position', [620 y+8 650 y+22]);
    W('lambda/1', ['nachylenie ' R{k, 1} '/1']); W(['nachylenie ' R{k, 1} '/1'], ['wartość dla 0, ' R{k, 1} '/1']);
    W(['wartość dla 0, ' R{k, 1} '/1'], [R{k, 1} '/1']);
end
B(s, 'Math Operations/Bias', 'lambda - 0,3', [160 280 230 310], 'Bias', '-0.3');
B(s, 'Discontinuities/Saturation', 'od 0', [280 280 320 310], 'UpperLimit', '1', 'LowerLimit', '0');
B(s, 'Math Operations/Gain', '-135:0,7', [370 280 440 310], 'Gain', '-135/0.7');
B(s, 'Math Operations/Bias', '300 A', [490 280 560 310], 'Bias', 'P.I_dc_max');
ports(s, {'lambda', 40, 55; 'I_cap', 620, 295});
W('lambda/1', 'lambda - 0,3/1'); W('lambda - 0,3/1', 'od 0/1'); W('od 0/1', '-135:0,7/1'); W('-135:0,7/1', '300 A/1'); W('300 A/1', 'I_cap/1');
end

function build_requirements(s)
B(s, 'Math Operations/Gain', 'w procentach', [140 40 200 70], 'Gain', '100');
B(s, 'Logic and Bit Operations/Compare To Constant', 'SOH ≥ 0,8', [140 110 210 140], 'relop', '>=', 'const', 'P.SOH_EOL');
B(s, 'Signal Attributes/Data Type Conversion', 'na double', [250 110 300 140], 'OutDataTypeStr', 'double');
accumulator(s, 'liczba miesięcy', [350 110], '1');
B(s, 'Math Operations/Gain', '1:12', [560 110 610 140], 'Gain', '1/12');
B(s, 'Logic and Bit Operations/Compare To Constant', 'litowanie < 0,05 p.p.', [140 190 210 220], 'relop', '<', 'const', '5e-4');
B(s, 'Math Operations/MinMax', 'maksimum', [250 260 280 310], 'Function', 'max', 'Inputs', '2');
B(s, 'Discrete/Unit Delay', 'poprzednie', [250 340 285 370], 'InitialCondition', '-100', 'SampleTime', '1');
B(s, 'Logic and Bit Operations/Compare To Constant', 'Tc < 40', [350 270 420 300], 'relop', '<', 'const', 'P.T_lim');
accumulator(s, 'suma energii', [350 430], '1');
B(s, 'Math Operations/Gain', '12:n', [560 430 610 460], 'Gain', '12/sh.n');
B(s, 'Logic and Bit Operations/Logical Operator', 'wszystkie', [560 180 590 310], 'Operator', 'AND', 'Inputs', '3');
B(s, 'Signal Attributes/Data Type Conversion', 'na double ', [640 230 690 260], 'OutDataTypeStr', 'double');
ports(s, {'SOH', 40, 55; 'Q_pl', 40, 205; 'Tmax', 40, 272; 'E', 40, 440; 'SOH_10', 760, 55; 'lata_80', 760, 125; 'W', 760, 245; 'Tc_max', 760, 385; 'E_rok', 760, 445});
W = wire(s);
W('SOH/1', 'w procentach/1'); W('w procentach/1', 'SOH_10/1'); W('SOH/1', 'SOH ≥ 0,8/1'); W('SOH ≥ 0,8/1', 'na double/1');
W('na double/1', 'liczba miesięcy/1'); W('liczba miesięcy/1', '1:12/1'); W('1:12/1', 'lata_80/1');
W('Q_pl/1', 'litowanie < 0,05 p.p./1'); W('Tmax/1', 'maksimum/1'); W('poprzednie/1', 'maksimum/2'); W('maksimum/1', 'poprzednie/1');
W('maksimum/1', 'Tc < 40/1'); W('maksimum/1', 'Tc_max/1'); W('E/1', 'suma energii/1'); W('suma energii/1', '12:n/1'); W('12:n/1', 'E_rok/1');
W('SOH ≥ 0,8/1', 'wszystkie/1'); W('litowanie < 0,05 p.p./1', 'wszystkie/2'); W('Tc < 40/1', 'wszystkie/3'); W('wszystkie/1', 'na double /1'); W('na double /1', 'W/1');
end

%% Sumator z pamięcią: y(k) = y(k-1) + u(k)
function accumulator(parent, name, xy, T)
s = new_sub(parent, name, [xy(1) xy(2)-10 xy(1)+110 xy(2)+40], {'u'}, {'y'});
B(s, 'Math Operations/Sum', 'suma', [120 50 150 110], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Discrete/Unit Delay', 'pamięć', [180 140 215 174], 'InitialCondition', '0', 'SampleTime', T);
ports(s, {'u', 40, 65; 'y', 260, 80});
W = wire(s);
W('u/1', 'suma/1'); W('pamięć/1', 'suma/2'); W('suma/1', 'pamięć/1'); W('suma/1', 'y/1');
mask(s, 'Sumator', 'y(k) = y(k-1) + u(k)', 'Σ', [0.97 0.97 0.90]);
end
