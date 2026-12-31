function model = build_ekf_blocks(model)
%BUILD_EKF_BLOCKS  Estymator SOC (filtr Kalmana EKF-AR) ze standardowych bloków.
%
%   build_ekf_blocks() zapisuje model simulink/btms_estymator.slx.
%
%   Podsystemy: ogniwo 1RC, czujniki, filtr Kalmana i ocena. Filtr dzieli się
%   na model pomiaru, wzmocnienie z wagą Hubera, korektę, adaptację wariancji
%   i predykcję. Macierze liczą bloki Product w trybie macierzowym.
%   Model nie zawiera bloków MATLAB Function. Krok 1 s, jak w skrypcie.
%   Parametry: ekf_blocks_params(r_scale, off_I, e_soc, Ta).
if nargin < 1, model = 'btms_estymator'; end
here = fileparts(mfilename('fullpath'));
load_system('simulink');
if bdIsLoaded(model), close_system(model, 0); end
f = fullfile(here, [model '.slx']);
if exist(f, 'file'), delete(f); end
new_system(model);
set_param(model, 'Solver', 'FixedStepDiscrete', 'FixedStep', '1', 'StopTime', 'ek.t_stop', ...
    'SaveOutput', 'off', 'SaveTime', 'off', 'SignalLogging', 'off', 'ReturnWorkspaceOutputs', 'on');
set_param(model, 'InitFcn', sprintf(['if ~(exist(''P'', ''var'') && exist(''ek'', ''var'') && isfield(ek, ''F0''))\n' ...
    '    addpath(fileparts(get_param(bdroot, ''FileName'')));\n    ekf_blocks_params();\nend']));

%% Sygnały wejściowe
src = {'Prąd ogniwa', 'ek.I', 'I', 80; 'Temperatura rdzenia', 'ek.Tc', 'Tc', 160; 'Temperatura z obserwatora', 'ek.Tc_hat', 'Tc_hat', 240; ...
    'Szum prądu', 'ek.nI', 'nI', 320; 'Szum napięcia', 'ek.nV', 'nV', 400};
for k = 1:5
    y = src{k, 4};
    B(model, 'Sources/From Workspace', src{k, 1}, [50 y 150 y+30], 'VariableName', src{k, 2}, 'SampleTime', '1', 'Interpolate', 'off', ...
        'OutputAfterFinalValue', 'Holding final value');
    tag_out(model, src{k, 1}, src(k, 3));
end

%% Podsystemy
c = new_sub(model, 'Ogniwo 1RC', [430 80 590 190], {'I', 'Tc'}, {'V', 'SOC'}); build_cell(c);
s = new_sub(model, 'Czujniki BMS', [430 270 590 400], {'I', 'V', 'nI', 'nV'}, {'I_m', 'V_m'}); build_sensors(s);
e = new_sub(model, 'Filtr Kalmana EKF-AR', [860 100 1060 280], {'I_m', 'V_m', 'Tc_hat'}, {'SOC_hat', 'b_hat', 'r_hat', 'sigma'}); build_filter(e);
q = new_sub(model, 'Ocena estymaty', [860 380 1060 480], {'SOC', 'SOC_hat'}, {'blad', 'rmse'}); build_score(q);
mask(c, 'Ogniwo 1RC', 'Obiekt: SOC, napięcie V1 i rezystancja r_scale razy większa niż w modelu filtru.', 'Ogniwo 1RC\nobiekt', [1.0 0.93 0.85]);
mask(s, 'Czujniki BMS', 'Prąd z przesunięciem, błędem wzmocnienia i szumem. Napięcie z szumem i próbkami odstającymi.', 'Czujniki BMS\nprąd i napięcie', [1.0 0.97 0.80]);
mask(e, 'Filtr Kalmana EKF-AR', 'Stan: SOC, V1, przesunięcie czujnika b, mnożnik rezystancji r. Adaptacja wariancji i waga Hubera.', ...
    'Filtr Kalmana\nEKF-AR, 4 stany', [0.87 0.93 1.0]);
mask(q, 'Ocena', 'Błąd SOC i RMSE po 10 minutach.', 'Ocena estymaty', [0.92 0.92 0.92]);
tag_in(model, 'Ogniwo 1RC', {'I', 'Tc'}); tag_out(model, 'Ogniwo 1RC', {'V', 'SOC'});
tag_in(model, 'Czujniki BMS', {'I', 'V', 'nI', 'nV'}); tag_out(model, 'Czujniki BMS', {'I_m', 'V_m'});
tag_in(model, 'Filtr Kalmana EKF-AR', {'I_m', 'V_m', 'Tc_hat'}); tag_out(model, 'Filtr Kalmana EKF-AR', {'SOC_hat', 'b_hat', 'r_hat', 'sigma'});
tag_in(model, 'Ocena estymaty', {'SOC', 'SOC_hat'}); tag_out(model, 'Ocena estymaty', {'blad', 'rmse'});

%% Podgląd i zapis
B(model, 'Sinks/Scope', 'SOC prawda i estymata', [1330 90 1365 140], 'NumInputPorts', '1');
B(model, 'Signal Routing/Mux', 'Mux SOC', [1290 90 1295 140], 'Inputs', '2', 'ShowName', 'off');
add_line(model, 'Mux SOC/1', 'SOC prawda i estymata/1'); tag_in(model, 'Mux SOC', {'SOC', 'SOC_hat'});
B(model, 'Sinks/Scope', 'Błąd, b i r', [1330 210 1365 280], 'NumInputPorts', '3'); tag_in(model, 'Błąd, b i r', {'blad', 'b_hat', 'r_hat'});
dsp = {'Błąd SOC [p.p.]', 'blad'; 'RMSE po 10 min [p.p.]', 'rmse'; 'Przesunięcie czujnika [A]', 'b_hat'; 'Mnożnik rezystancji', 'r_hat'};
for k = 1:4
    y = 330 + 60*(k-1);
    B(model, 'Sinks/Display', dsp{k, 1}, [1290 y 1400 y+28], 'Format', 'short'); tag_in(model, dsp{k, 1}, dsp(k, 2));
end
logs = {'SOC', 'SOC_hat', 'b_hat', 'r_hat', 'sigma'};
for k = 1:5
    y = 80 + 60*(k-1);
    B(model, 'Sinks/To Workspace', ['log_' logs{k}], [1580 y 1660 y+26], 'VariableName', ['log_' logs{k}], 'SaveFormat', 'Array');
    tag_in(model, ['log_' logs{k}], logs(k));
end
note(model, ['Estymator SOC: filtr Kalmana adaptacyjny i odporny (E26). Model ze standardowych bloków, bez MATLAB Function.' newline ...
    'Wybór: ekf_blocks_params(mnożnik_rezystancji, przesunięcie_czujnika_A, błąd_SOC, otoczenie), potem Run.' newline ...
    'Porównanie ze skryptem MATLAB: run_ekf_blocks' newline ...
    'Karol Fabianek, Paweł Fortuna. Sterowanie adaptacyjne i odporne, Politechnika Opolska'], [50 560 900 640]);
save_system(model, f);
close_system(model, 0);
fprintf('   model estymatora zapisany: %s\n', f);
end

%% Rezystancja modelu: R0 = R0_ref f_T(T) f_SOC(SOC)
function build_resistance(s)
B(s, 'Math Operations/Bias', 'T w K', [100 40 150 70], 'Bias', '273.15');
B(s, 'Math Operations/Math Function', '1:T', [190 40 230 70], 'Operator', 'reciprocal');
B(s, 'Math Operations/Bias', '1:T - 1:Tref', [270 40 330 70], 'Bias', '-1/298.15');
B(s, 'Math Operations/Gain', 'Ea:R', [370 40 420 70], 'Gain', 'P.Ea_R/P.Rgas');
B(s, 'Math Operations/Math Function', 'exp', [460 40 500 70], 'Operator', 'exp');
B(s, 'Discontinuities/Saturation', '0,3..12', [540 40 580 70], 'UpperLimit', '12', 'LowerLimit', '0.3');
B(s, 'Math Operations/Gain', '-kR', [190 140 240 170], 'Gain', '-P.kR_soc');
B(s, 'Math Operations/Bias', '1 + 0,5 kR', [290 140 350 170], 'Bias', '1 + 0.5*P.kR_soc');
B(s, 'Math Operations/Product', 'f_T f_SOC', [640 45 670 165]);
B(s, 'Math Operations/Gain', 'R0_ref', [720 60 770 90], 'Gain', 'P.R0_ref');
B(s, 'Math Operations/Gain', 'R1_ref', [720 125 770 155], 'Gain', 'P.R1_ref');
ports(s, {'T', 40, 55; 'SOC', 40, 155; 'R0', 830, 75; 'R1', 830, 140});
W = wire(s);
W('T/1', 'T w K/1'); W('T w K/1', '1:T/1'); W('1:T/1', '1:T - 1:Tref/1'); W('1:T - 1:Tref/1', 'Ea:R/1'); W('Ea:R/1', 'exp/1');
W('exp/1', '0,3..12/1'); W('0,3..12/1', 'f_T f_SOC/1'); W('SOC/1', '-kR/1'); W('-kR/1', '1 + 0,5 kR/1'); W('1 + 0,5 kR/1', 'f_T f_SOC/2');
W('f_T f_SOC/1', 'R0_ref/1'); W('f_T f_SOC/1', 'R1_ref/1'); W('R0_ref/1', 'R0/1'); W('R1_ref/1', 'R1/1');
end

function r = resistance(parent, pos)
r = new_sub(parent, 'Rezystancja', pos, {'T', 'SOC'}, {'R0', 'R1'}); build_resistance(r);
mask(r, 'Rezystancja ogniwa', 'R = R_ref exp(Ea/R (1/T - 1/Tref)) (1 + kR (0,5 - SOC))', 'R(T, SOC)', [1.0 0.93 0.85]);
end

%% Obiekt: ogniwo 1RC
function build_cell(s)
resistance(s, [160 200 260 280]);
B(s, 'Math Operations/Gain', 'r_scale R0', [310 205 360 235], 'Gain', 'ek.r_scale');
B(s, 'Math Operations/Gain', 'r_scale R1', [310 255 360 285], 'Gain', 'ek.r_scale*(1 - ek.a)');
B(s, 'Math Operations/Product', 'R0 I', [420 180 450 230]);
B(s, 'Math Operations/Product', 'R1 (1-a) I', [420 260 450 310]);
B(s, 'Math Operations/Gain', '1:3600Q', [420 40 480 70], 'Gain', 'ek.q');
B(s, 'Discrete/Discrete-Time Integrator', 'SOC ', [530 35 580 75], 'IntegratorMethod', 'Integration: Forward Euler', 'InitialCondition', 'ek.soc0', ...
    'SampleTime', '1', 'LimitOutput', 'on', 'UpperSaturationLimit', '1', 'LowerSaturationLimit', '0');
B(s, 'Lookup Tables/1-D Lookup Table', 'OCV(SOC)', [630 105 690 145], 'BreakpointsForDimension1', 'P.ocv_soc', 'Table', 'P.ocv_v', 'ExtrapMethod', 'Clip');
B(s, 'Math Operations/Sum', 'V1+', [500 270 530 330], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Discrete/Unit Delay', 'V1 ', [580 285 620 315], 'InitialCondition', '0', 'SampleTime', '1');
B(s, 'Math Operations/Gain', 'a', [580 350 620 380], 'Gain', 'ek.a', 'Orientation', 'left');
B(s, 'Math Operations/Sum', 'V = OCV + V1 + R0 I', [740 110 770 230], 'Inputs', '+++', 'IconShape', 'rectangular');
ports(s, {'I', 40, 55; 'Tc', 40, 220; 'SOC', 830, 55; 'V', 830, 170});
W = wire(s);
W('I/1', '1:3600Q/1'); W('1:3600Q/1', 'SOC /1'); W('SOC /1', 'SOC/1'); W('SOC /1', 'OCV(SOC)/1'); W('Tc/1', 'Rezystancja/1'); W('SOC /1', 'Rezystancja/2');
W('Rezystancja/1', 'r_scale R0/1'); W('Rezystancja/2', 'r_scale R1/1'); W('I/1', 'R0 I/1'); W('r_scale R0/1', 'R0 I/2');
W('r_scale R1/1', 'R1 (1-a) I/1'); W('I/1', 'R1 (1-a) I/2'); W('R1 (1-a) I/1', 'V1+/1'); W('V1+/1', 'V1 /1'); W('V1 /1', 'a/1'); W('a/1', 'V1+/2');
W('OCV(SOC)/1', 'V = OCV + V1 + R0 I/1'); W('R0 I/1', 'V = OCV + V1 + R0 I/2'); W('V1 /1', 'V = OCV + V1 + R0 I/3'); W('V = OCV + V1 + R0 I/1', 'V/1');
end

function build_sensors(s)
B(s, 'Math Operations/Gain', 'wzmocnienie', [130 50 190 80], 'Gain', 'ek.gain');
B(s, 'Math Operations/Bias', 'przesunięcie', [240 50 300 80], 'Bias', 'ek.off');
B(s, 'Math Operations/Sum', 'I_m ', [370 50 400 110], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Sum', 'V_m ', [370 180 400 240], 'Inputs', '++', 'IconShape', 'rectangular');
ports(s, {'I', 40, 65; 'nI', 40, 130; 'V', 40, 195; 'nV', 40, 260; 'I_m', 480, 80; 'V_m', 480, 210});
W = wire(s);
W('I/1', 'wzmocnienie/1'); W('wzmocnienie/1', 'przesunięcie/1'); W('przesunięcie/1', 'I_m /1'); W('nI/1', 'I_m /2'); W('I_m /1', 'I_m/1');
W('V/1', 'V_m /1'); W('nV/1', 'V_m /2'); W('V_m /1', 'V_m/1');
end

%% Filtr: pięć podsystemów połączonych etykietami
function build_filter(s)
m = new_sub(s, 'Model pomiaru', [330 60 480 170], {'x', 'I_m', 'T'}, {'Vp', 'h', 'R1'}); build_measurement(m);
k = new_sub(s, 'Wzmocnienie', [680 60 830 190], {'V_m', 'Vp', 'h', 'C', 'R'}, {'nu', 'K', 'Rw', 'nu2'}); build_gain(k);
c = new_sub(s, 'Korekta', [330 280 480 410], {'x', 'C', 'nu', 'K', 'h', 'Rw'}, {'xk', 'Ck'}); build_correction(c);
a = new_sub(s, 'Adaptacja R', [680 290 830 380], {'nu2', 'h', 'Ck'}, {'R'}); build_adaptation(a);
p = new_sub(s, 'Predykcja', [330 510 480 620], {'xk', 'Ck', 'I_m', 'R1'}, {'x', 'C'}); build_prediction(p);
mask(m, 'Model pomiaru', 'Vp = OCV(SOC) + V1 + r R0 I i pochodne h = [dOCV/dSOC; 1; -r R0; R0 I].', 'Model pomiaru\nVp, h', [1.0 0.93 0.85]);
mask(k, 'Wzmocnienie Kalmana', 'S = h''C h + R w^2, K = C h/S, waga Hubera w = max(1, |nu|/(3 sqrt(S0))).', 'Wzmocnienie K\nwaga Hubera', [0.87 0.93 1.0]);
mask(c, 'Korekta', 'x = x + K nu, C = (I - K h'')C(I - K h'')'' + K R w^2 K''.', 'Korekta\nx, C', [0.88 0.96 0.88]);
mask(a, 'Adaptacja wariancji pomiaru', 'Filtr mocy innowacji 60 s, R = max(R_nom, C_inn - h''C h).', 'Adaptacja\nwariancji R', [0.98 0.90 0.90]);
mask(p, 'Predykcja', 'Krok 1 s: SOC i V1 z modelu ogniwa, C = F C F'' + Q. Pamięć stanu x i C.', 'Predykcja\nx, C', [0.93 0.90 1.0]);
B(s, 'Signal Routing/Demux', 'x = [SOC V1 b r]', [780 500 785 620], 'Outputs', '4');
B(s, 'Math Operations/Gain', 'np', [860 555 900 585], 'Gain', 'P.np');
B(s, 'Sinks/Terminator', 'koniec V1', [840 528 852 540], 'ShowName', 'off');
B(s, 'Math Operations/Gain', 'C(1,1)', [780 680 840 710], 'Gain', '[1 0 0 0]', 'Multiplication', 'Matrix(K*u)');
B(s, 'Math Operations/Gain', 'kolumna 1', [880 680 940 710], 'Gain', '[1;0;0;0]', 'Multiplication', 'Matrix(u*K)');
B(s, 'Math Operations/Sqrt', 'odchylenie SOC', [980 680 1020 710]);
ports(s, {'I_m', 40, 60; 'V_m', 40, 110; 'Tc_hat', 40, 160; 'SOC_hat', 1080, 515; 'b_hat', 1080, 570; 'r_hat', 1080, 605; 'sigma', 1080, 695});
tag_out(s, 'I_m', {'I_m'}); tag_out(s, 'V_m', {'V_m'}); tag_out(s, 'Tc_hat', {'T'});
tag_in(s, 'Model pomiaru', {'x', 'I_m', 'T'}); tag_out(s, 'Model pomiaru', {'Vp', 'h', 'R1'});
tag_in(s, 'Wzmocnienie', {'V_m', 'Vp', 'h', 'C', 'R'}); tag_out(s, 'Wzmocnienie', {'nu', 'K', 'Rw', 'nu2'});
tag_in(s, 'Korekta', {'x', 'C', 'nu', 'K', 'h', 'Rw'}); tag_out(s, 'Korekta', {'xk', 'Ck'});
tag_in(s, 'Adaptacja R', {'nu2', 'h', 'Ck'}); tag_out(s, 'Adaptacja R', {'R'});
tag_in(s, 'Predykcja', {'xk', 'Ck', 'I_m', 'R1'}); tag_out(s, 'Predykcja', {'x', 'C'});
tag_in(s, 'x = [SOC V1 b r]', {'x'}); tag_in(s, 'C(1,1)', {'C'});
W = wire(s);
W('x = [SOC V1 b r]/1', 'SOC_hat/1'); W('x = [SOC V1 b r]/2', 'koniec V1/1'); W('x = [SOC V1 b r]/3', 'np/1'); W('np/1', 'b_hat/1'); W('x = [SOC V1 b r]/4', 'r_hat/1');
W('C(1,1)/1', 'kolumna 1/1'); W('kolumna 1/1', 'odchylenie SOC/1'); W('odchylenie SOC/1', 'sigma/1');
end

function build_measurement(s)
B(s, 'Signal Routing/Demux', 'x ', [100 60 105 280], 'Outputs', '4');
resistance(s, [250 420 350 500]);
B(s, 'Math Operations/Sum', 'I = I_m - b', [190 300 220 350], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Lookup Tables/1-D Lookup Table', 'OCV(SOC)', [420 40 480 80], 'BreakpointsForDimension1', 'P.ocv_soc', 'Table', 'P.ocv_v', 'ExtrapMethod', 'Clip');
sl = new_sub(s, 'Nachylenie OCV', [420 110 520 150], {'SOC'}, {'dOCV'}); build_slope(sl);
mask(sl, 'Nachylenie OCV', 'Różnica centralna o szerokości 4% SOC.', 'dOCV:dSOC', [0.97 0.97 0.90]);
B(s, 'Math Operations/Product', 'R0 I', [420 320 450 380]);
B(s, 'Math Operations/Product', 'r R0 I', [520 260 550 320]);
B(s, 'Math Operations/Product', 'r R0', [420 420 450 480]);
B(s, 'Math Operations/Gain', '-1', [520 435 560 465], 'Gain', '-1');
B(s, 'Math Operations/Sum', 'Vp ', [640 40 670 200], 'Inputs', '+++', 'IconShape', 'rectangular');
B(s, 'Sources/Constant', 'jeden', [600 235 630 265], 'Value', '1');
B(s, 'Signal Routing/Mux', 'h ', [720 210 725 420], 'Inputs', '4');
B(s, 'Math Operations/Reshape', 'kolumna', [760 300 800 330], 'OutputDimensionality', 'Column vector (2-D)');
ports(s, {'x', 30, 170; 'I_m', 30, 312; 'T', 30, 440; 'Vp', 880, 120; 'h', 880, 315; 'R1', 880, 480});
W = wire(s);
W('x/1', 'x /1'); W('x /1', 'OCV(SOC)/1'); W('x /1', 'Nachylenie OCV/1'); W('I_m/1', 'I = I_m - b/1'); W('x /3', 'I = I_m - b/2');
W('T/1', 'Rezystancja/1'); W('x /1', 'Rezystancja/2'); W('I = I_m - b/1', 'R0 I/1'); W('Rezystancja/1', 'R0 I/2');
W('x /4', 'r R0 I/1'); W('R0 I/1', 'r R0 I/2'); W('x /4', 'r R0/1'); W('Rezystancja/1', 'r R0/2'); W('r R0/1', '-1/1');
W('OCV(SOC)/1', 'Vp /1'); W('x /2', 'Vp /2'); W('r R0 I/1', 'Vp /3'); W('Vp /1', 'Vp/1');
W('Nachylenie OCV/1', 'h /1'); W('jeden/1', 'h /2'); W('-1/1', 'h /3'); W('R0 I/1', 'h /4'); W('h /1', 'kolumna/1'); W('kolumna/1', 'h/1');
W('Rezystancja/2', 'R1/1');
end

function build_slope(s)
sg = {'+', '-'};
for k = 1:2
    y = 40 + 100*(k-1);
    B(s, 'Math Operations/Bias', ['SOC ' sg{k} ' 2%'], [100 y 150 y+30], 'Bias', [sg{k} '0.02']);
    B(s, 'Discontinuities/Saturation', ['0..1 ' sg{k}], [190 y 230 y+30], 'UpperLimit', '1', 'LowerLimit', '0');
    B(s, 'Lookup Tables/1-D Lookup Table', ['OCV ' sg{k}], [290 y 350 y+36], 'BreakpointsForDimension1', 'P.ocv_soc', 'Table', 'P.ocv_v', 'ExtrapMethod', 'Clip');
end
B(s, 'Math Operations/Sum', 'dU', [420 50 450 160], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Sum', 'dSOC', [420 200 450 260], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Product', 'dU:dSOC', [510 90 540 240], 'Inputs', '*/');
ports(s, {'SOC', 30, 105; 'dOCV', 600, 165});
W = wire(s);
for k = 1:2
    W('SOC/1', ['SOC ' sg{k} ' 2%/1']); W(['SOC ' sg{k} ' 2%/1'], ['0..1 ' sg{k} '/1']); W(['0..1 ' sg{k} '/1'], ['OCV ' sg{k} '/1']);
    W(['OCV ' sg{k} '/1'], sprintf('dU/%d', k)); W(['0..1 ' sg{k} '/1'], sprintf('dSOC/%d', k));
end
W('dU/1', 'dU:dSOC/1'); W('dSOC/1', 'dU:dSOC/2'); W('dU:dSOC/1', 'dOCV/1');
end

function mat(s, name, pos, inputs)
B(s, 'Math Operations/Product', name, pos, 'Inputs', inputs, 'Multiplication', 'Matrix(*)');
end

function build_gain(s)
B(s, 'Math Operations/Sum', 'nu = V_m - Vp', [120 40 150 90], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Math Function', 'h''', [120 220 160 250], 'Operator', 'transpose');
mat(s, 'C h', [230 280 260 350], '**');
mat(s, 'h'' C h', [320 220 350 290], '**');
B(s, 'Math Operations/Sum', 'S0', [410 230 440 290], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Sqrt', 'sqrt S0', [480 245 520 275]);
B(s, 'Math Operations/Gain', '3 sigma', [560 245 610 275], 'Gain', 'P.ekf.huber');
B(s, 'Math Operations/Abs', '|nu|', [560 100 600 130]);
B(s, 'Math Operations/Product', '|nu|:3s', [660 110 690 260], 'Inputs', '*/');
B(s, 'Sources/Constant', 'jeden', [660 55 690 85], 'Value', '1');
B(s, 'Math Operations/MinMax', 'w', [740 60 770 200], 'Function', 'max', 'Inputs', '2');
B(s, 'Math Operations/Math Function', 'w²', [810 115 850 145], 'Operator', 'square');
B(s, 'Math Operations/Product', 'R w²', [900 120 930 200]);
B(s, 'Math Operations/Sum', 'S', [980 220 1010 290], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Product', 'K = C h:S', [1080 270 1110 350], 'Inputs', '*/');
B(s, 'Math Operations/Math Function', 'nu²', [900 40 940 70], 'Operator', 'square');
B(s, 'Math Operations/Gain', '9 S', [1080 170 1130 200], 'Gain', 'P.ekf.huber^2');
B(s, 'Math Operations/MinMax', 'min(nu², 9 S)', [1190 100 1220 200], 'Function', 'min', 'Inputs', '2');
ports(s, {'V_m', 30, 52; 'Vp', 30, 78; 'h', 30, 235; 'C', 30, 300; 'R', 30, 400; 'nu', 1300, 25; 'nu2', 1300, 150; 'Rw', 1300, 235; 'K', 1300, 310});
W = wire(s);
W('V_m/1', 'nu = V_m - Vp/1'); W('Vp/1', 'nu = V_m - Vp/2'); W('h/1', 'h''/1'); W('C/1', 'C h/1'); W('h/1', 'C h/2');
W('h''/1', 'h'' C h/1'); W('C h/1', 'h'' C h/2'); W('h'' C h/1', 'S0/1'); W('R/1', 'S0/2'); W('S0/1', 'sqrt S0/1'); W('sqrt S0/1', '3 sigma/1');
W('nu = V_m - Vp/1', '|nu|/1'); W('|nu|/1', '|nu|:3s/1'); W('3 sigma/1', '|nu|:3s/2'); W('jeden/1', 'w/1'); W('|nu|:3s/1', 'w/2'); W('w/1', 'w²/1');
W('w²/1', 'R w²/1'); W('R/1', 'R w²/2'); W('R w²/1', 'S/1'); W('h'' C h/1', 'S/2'); W('C h/1', 'K = C h:S/1'); W('S/1', 'K = C h:S/2');
W('nu = V_m - Vp/1', 'nu²/1'); W('S/1', '9 S/1'); W('nu²/1', 'min(nu², 9 S)/1'); W('9 S/1', 'min(nu², 9 S)/2');
W('nu = V_m - Vp/1', 'nu/1'); W('min(nu², 9 S)/1', 'nu2/1'); W('R w²/1', 'Rw/1'); W('K = C h:S/1', 'K/1');
end

function build_correction(s)
B(s, 'Math Operations/Product', 'K nu', [140 110 170 170]);
B(s, 'Math Operations/Sum', 'x + K nu', [240 40 270 160], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Discontinuities/Saturation', '0 ≤ SOC ≤ 1, 0,4 ≤ r ≤ 3', [340 85 390 115], 'UpperLimit', '[1; inf; inf; 3]', 'LowerLimit', '[0; -inf; -inf; 0.4]');
B(s, 'Math Operations/Math Function', 'h''', [140 280 180 310], 'Operator', 'transpose');
mat(s, 'K h''', [240 240 270 310], '**');
B(s, 'Sources/Constant', 'I4', [240 180 280 210], 'Value', 'eye(4)');
B(s, 'Math Operations/Sum', 'A = I - K h''', [340 190 370 290], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Math Function', 'A''', [420 270 460 300], 'Operator', 'transpose');
mat(s, 'A C A''', [540 210 570 330], '***');
B(s, 'Math Operations/Math Function', 'K''', [340 430 380 460], 'Operator', 'transpose');
mat(s, 'K K''', [440 380 470 450], '**');
B(s, 'Math Operations/Product', 'K Rw K''', [540 390 570 480]);
B(s, 'Math Operations/Sum', 'C + ', [650 250 680 440], 'Inputs', '++', 'IconShape', 'rectangular');
ports(s, {'x', 30, 70; 'K', 30, 125; 'nu', 30, 155; 'h', 30, 295; 'C', 30, 350; 'Rw', 30, 500; 'xk', 760, 100; 'Ck', 760, 345});
W = wire(s);
W('K/1', 'K nu/1'); W('nu/1', 'K nu/2'); W('x/1', 'x + K nu/1'); W('K nu/1', 'x + K nu/2'); W('x + K nu/1', '0 ≤ SOC ≤ 1, 0,4 ≤ r ≤ 3/1'); W('0 ≤ SOC ≤ 1, 0,4 ≤ r ≤ 3/1', 'xk/1');
W('h/1', 'h''/1'); W('K/1', 'K h''/1'); W('h''/1', 'K h''/2'); W('I4/1', 'A = I - K h''/1'); W('K h''/1', 'A = I - K h''/2'); W('A = I - K h''/1', 'A''/1');
W('A = I - K h''/1', 'A C A''/1'); W('C/1', 'A C A''/2'); W('A''/1', 'A C A''/3'); W('K/1', 'K''/1'); W('K/1', 'K K''/1'); W('K''/1', 'K K''/2');
W('K K''/1', 'K Rw K''/1'); W('Rw/1', 'K Rw K''/2'); W('A C A''/1', 'C + /1'); W('K Rw K''/1', 'C + /2'); W('C + /1', 'Ck/1');
end

function build_adaptation(s)
B(s, 'Math Operations/Sum', 'nu² - C_inn', [130 50 160 110], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:60 s', [210 65 260 95], 'Gain', '1/P.ekf.T_inn');
B(s, 'Math Operations/Sum', 'C_inn', [330 60 360 130], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Discrete/Unit Delay', 'C_inn poprzednie', [330 170 370 200], 'InitialCondition', 'ek.R0', 'SampleTime', '1', 'Orientation', 'left');
B(s, 'Math Operations/Math Function', 'h''', [130 270 170 300], 'Operator', 'transpose');
mat(s, 'h'' C h', [330 260 360 370], '***');
B(s, 'Math Operations/Sum', 'C_inn - h'' C h', [450 80 480 180], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Sources/Constant', 'R nominalne', [450 210 500 240], 'Value', 'ek.R0');
B(s, 'Math Operations/MinMax', 'maksimum', [560 120 590 230], 'Function', 'max', 'Inputs', '2');
B(s, 'Discrete/Unit Delay', 'R na następny krok', [650 160 690 190], 'InitialCondition', 'ek.R0', 'SampleTime', '1');
ports(s, {'nu2', 30, 65; 'h', 30, 285; 'Ck', 30, 330; 'R', 760, 175});
W = wire(s);
W('nu2/1', 'nu² - C_inn/1'); W('nu² - C_inn/1', '1:60 s/1'); W('1:60 s/1', 'C_inn/1'); W('C_inn/1', 'C_inn poprzednie/1'); W('C_inn poprzednie/1', 'C_inn/2'); W('C_inn poprzednie/1', 'nu² - C_inn/2');
W('h/1', 'h''/1'); W('h''/1', 'h'' C h/1'); W('Ck/1', 'h'' C h/2'); W('h/1', 'h'' C h/3'); W('C_inn/1', 'C_inn - h'' C h/1'); W('h'' C h/1', 'C_inn - h'' C h/2');
W('C_inn - h'' C h/1', 'maksimum/1'); W('R nominalne/1', 'maksimum/2'); W('maksimum/1', 'R na następny krok/1'); W('R na następny krok/1', 'R/1');
end

function build_prediction(s)
B(s, 'Signal Routing/Demux', 'x po korekcie', [110 50 115 260], 'Outputs', '4');
B(s, 'Math Operations/Sum', 'I = I_m - b', [210 290 240 340], 'Inputs', '+-', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', '1:3600Q', [320 40 380 70], 'Gain', 'ek.q');
B(s, 'Math Operations/Sum', 'SOC+', [440 45 470 105], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Discontinuities/Saturation', '0..1', [520 60 560 90], 'UpperLimit', '1', 'LowerLimit', '0');
B(s, 'Math Operations/Gain', 'a', [320 105 360 135], 'Gain', 'ek.a');
B(s, 'Math Operations/Product', 'R1 I', [320 310 350 370]);
B(s, 'Math Operations/Product', 'r R1 I', [400 250 430 330]);
B(s, 'Math Operations/Gain', '1 - a', [480 275 530 305], 'Gain', '1 - ek.a');
B(s, 'Math Operations/Sum', 'V1+', [600 110 630 180], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Signal Routing/Mux', 'x+', [700 60 705 260], 'Inputs', '4');
B(s, 'Math Operations/Reshape', 'kolumna', [740 145 780 175], 'OutputDimensionality', 'Column vector (2-D)');
B(s, 'Discrete/Unit Delay', 'pamięć x', [830 145 870 175], 'InitialCondition', 'ek.x0', 'SampleTime', '1');
B(s, 'Math Operations/Product', 'r R1', [320 420 350 480]);
B(s, 'Math Operations/Gain', 'F_b', [420 435 470 465], 'Gain', 'ek.Fb');
B(s, 'Math Operations/Gain', 'F_r', [420 500 470 530], 'Gain', 'ek.Fr');
B(s, 'Sources/Constant', 'F_0', [420 370 470 400], 'Value', 'ek.F0');
B(s, 'Math Operations/Sum', 'F', [530 380 560 520], 'Inputs', '+++', 'IconShape', 'rectangular');
B(s, 'Math Operations/Math Function', 'F''', [610 490 650 520], 'Operator', 'transpose');
mat(s, 'F C F''', [700 420 730 540], '***');
B(s, 'Sources/Constant', 'Q', [700 340 750 370], 'Value', 'ek.Q');
B(s, 'Math Operations/Sum', 'F C F'' + Q', [780 390 810 490], 'Inputs', '++', 'IconShape', 'rectangular');
B(s, 'Discrete/Unit Delay', 'pamięć C', [860 425 900 455], 'InitialCondition', 'ek.C0', 'SampleTime', '1');
ports(s, {'xk', 30, 155; 'I_m', 30, 302; 'R1', 30, 460; 'Ck', 30, 580; 'x', 960, 160; 'C', 960, 440});
W = wire(s);
W('xk/1', 'x po korekcie/1'); W('I_m/1', 'I = I_m - b/1'); W('x po korekcie/3', 'I = I_m - b/2'); W('I = I_m - b/1', '1:3600Q/1');
W('1:3600Q/1', 'SOC+/1'); W('x po korekcie/1', 'SOC+/2'); W('SOC+/1', '0..1/1'); W('0..1/1', 'x+/1'); W('x po korekcie/2', 'a/1'); W('a/1', 'V1+/1');
W('I = I_m - b/1', 'R1 I/1'); W('R1/1', 'R1 I/2'); W('x po korekcie/4', 'r R1 I/1'); W('R1 I/1', 'r R1 I/2'); W('r R1 I/1', '1 - a/1'); W('1 - a/1', 'V1+/2');
W('V1+/1', 'x+/2'); W('x po korekcie/3', 'x+/3'); W('x po korekcie/4', 'x+/4'); W('x+/1', 'kolumna/1'); W('kolumna/1', 'pamięć x/1'); W('pamięć x/1', 'x/1');
W('x po korekcie/4', 'r R1/1'); W('R1/1', 'r R1/2'); W('r R1/1', 'F_b/1'); W('R1 I/1', 'F_r/1'); W('F_0/1', 'F/1'); W('F_b/1', 'F/2'); W('F_r/1', 'F/3');
W('F/1', 'F''/1'); W('F/1', 'F C F''/1'); W('Ck/1', 'F C F''/2'); W('F''/1', 'F C F''/3'); W('Q/1', 'F C F'' + Q/1'); W('F C F''/1', 'F C F'' + Q/2');
W('F C F'' + Q/1', 'pamięć C/1'); W('pamięć C/1', 'C/1');
end

%% Błąd i RMSE od 10. minuty
function build_score(s)
B(s, 'Math Operations/Sum', 'SOC_hat - SOC', [120 50 150 110], 'Inputs', '-+', 'IconShape', 'rectangular');
B(s, 'Math Operations/Gain', 'p.p.', [210 65 260 95], 'Gain', '100');
B(s, 'Math Operations/Math Function', 'e²', [320 125 360 155], 'Operator', 'square');
B(s, 'Sources/Step', 'od 10 min', [210 200 240 230], 'Time', '600', 'Before', '0', 'After', '1', 'SampleTime', '1');
B(s, 'Math Operations/Product', 'e² w oknie', [420 130 450 200]);
B(s, 'Discrete/Discrete-Time Integrator', 'suma e²', [510 145 550 185], 'IntegratorMethod', 'Integration: Forward Euler', 'SampleTime', '1');
B(s, 'Discrete/Discrete-Time Integrator', 'czas', [510 220 550 260], 'IntegratorMethod', 'Integration: Forward Euler', 'SampleTime', '1');
B(s, 'Math Operations/Bias', 'bez dzielenia przez 0', [590 225 640 255], 'Bias', 'eps');
B(s, 'Math Operations/Product', 'średnia', [690 150 720 250], 'Inputs', '*/');
B(s, 'Math Operations/Sqrt', 'pierwiastek', [770 185 810 215]);
ports(s, {'SOC', 30, 65; 'SOC_hat', 30, 95; 'blad', 870, 80; 'rmse', 870, 200});
W = wire(s);
W('SOC/1', 'SOC_hat - SOC/1'); W('SOC_hat/1', 'SOC_hat - SOC/2'); W('SOC_hat - SOC/1', 'p.p./1'); W('p.p./1', 'blad/1'); W('p.p./1', 'e²/1');
W('e²/1', 'e² w oknie/1'); W('od 10 min/1', 'e² w oknie/2'); W('e² w oknie/1', 'suma e²/1'); W('od 10 min/1', 'czas/1');
W('suma e²/1', 'średnia/1'); W('czas/1', 'bez dzielenia przez 0/1'); W('bez dzielenia przez 0/1', 'średnia/2'); W('średnia/1', 'pierwiastek/1'); W('pierwiastek/1', 'rmse/1');
end
