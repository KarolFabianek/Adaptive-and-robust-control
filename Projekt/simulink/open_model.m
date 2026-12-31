function [ok, msg] = open_model(name)
%OPEN_MODEL  Otwiera schemat modelu Simulink z tego folderu.
%
%   open_model btms_bloki           sesja szybkiego ładowania (domyślnie)
%   open_model btms_regulatory      regulatory chłodzenia
%   open_model btms_10_lat          pętla SOH przez 10 lat
%   open_model btms_estymator       filtr Kalmana EKF-AR
%   open_model btms_life_simulink   pierwsza wersja z blokami MATLAB Function
%
%   Gdy system blokuje okno edytora Simulinka, funkcja pokazuje obraz schematu.
%   Model jest wtedy wczytany i można go symulować poleceniem sim(nazwa).
if nargin < 1, name = 'btms_bloki'; end
pic = struct('btms_bloki', 'e22_simulink_bloki', 'btms_regulatory', 'e24_simulink_bloki', ...
    'btms_10_lat', 'e25_simulink_bloki', 'btms_estymator', 'e26_simulink_bloki', 'btms_life_simulink', 'e09_simulink_diagram');
if ~isfield(pic, name), error('open_model:name', 'Nieznany model: %s. Dostępne: %s.', name, strjoin(fieldnames(pic)', ', ')); end
here = fileparts(mfilename('fullpath')); ok = true; msg = '';
load_system(fullfile(here, [name '.slx']));
try
    open_system(name);
catch err
    ok = false;
    msg = ['Nie można otworzyć okna Simulinka. Model ' name ' jest wczytany i symulacja działa.'];
    if contains(err.message, 'SharedLibraryException')
        msg = [msg ' Przyczyną jest blokada biblioteki przez Windows (kontrola aplikacji), a nie błąd projektu.'];
    end
end
if ok || nargout > 0, return, end
fprintf('%s\nPokazuję obraz schematu. Symulacja: so = sim(''%s'');\n', msg, name);
figure('Name', name, 'NumberTitle', 'off', 'Color', 'w');
image(imread(fullfile(fileparts(here), 'figures', [pic.(name) '.png']))); axis image off
end
