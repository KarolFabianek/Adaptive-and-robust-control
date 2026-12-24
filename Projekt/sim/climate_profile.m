function C = climate_profile(name, source)
%CLIMATE_PROFILE  Model temperatury otoczenia w roku i w dobie.
%
%   C = climate_profile(name)            sinusoida roczna i dobowa (model bazowy)
%   C = climate_profile(name, 'normy')   średnie miesięczne z norm klimatycznych 1991-2020
%
%   Sinusoida: Ta(d, h) = T_mean - A_year cos(2 pi (d - 15)/365) + A_day cos(2 pi (h - 15)/24).
%   Minimum roczne przypada w połowie stycznia, maksimum dobowe o 15:00.
%
%   opole    klimat umiarkowany: średnio 8,5°C, styczeń -2°C, lipiec 19°C
%   madryt   klimat ciepły:      średnio 15°C, styczeń 5,5°C, lipiec 24,5°C
%   dubaj    klimat gorący:      średnio 28°C, styczeń 19,5°C, lipiec 36,5°C
%
%   Normy 1991-2020: średnia dobowa, średnie maksimum i średnie minimum
%   w każdym miesiącu. Średnia dobowa i amplituda dobowa (połowa różnicy
%   maksimum i minimum) są interpolowane liniowo między środkami miesięcy.
%     Opole         IMGW-PIB, stacja Opole
%     Madryt        AEMET, stacja Madrid Retiro
%     Dubaj         NOAA, stacja Dubai International Airport
%   Wartości przepisane z tabel klimatycznych w Wikipedii (stan 24.12.2026),
%   które podają te źródła.
if nargin < 2, source = 'sinus'; end
switch lower(name)
    case 'opole'
        C = struct('name', 'Opole', 'T_mean', 8.5, 'A_year', 10.5, 'A_day', 5);
        N.mean = [-0.5 0.7 4.1 9.6 14.2 17.8 19.7 19.4 14.5 9.6 5.0 0.8];
        N.max  = [2.5 4.3 8.9 15.5 20.2 23.6 25.8 25.6 20.1 14.2 8.2 3.5];
        N.min  = [-3.4 -2.5 0.0 4.0 8.5 12.2 14.0 13.7 9.6 5.8 2.1 -1.9];
        N.src  = 'IMGW-PIB, Opole, 1991-2020';
    case 'madryt'
        C = struct('name', 'Madryt', 'T_mean', 15.0, 'A_year', 9.5, 'A_day', 7);
        N.mean = [6.5 8.0 11.3 13.6 17.5 22.8 26.2 25.7 21.0 15.4 10.0 7.0];
        N.max  = [10.0 12.2 16.2 18.9 23.2 28.9 32.8 32.0 26.5 19.7 13.5 10.3];
        N.min  = [3.0 3.7 6.3 8.2 11.9 16.5 19.5 19.3 15.5 11.1 6.4 3.7];
        N.src  = 'AEMET, Madrid Retiro, 1991-2020';
    case 'dubaj'
        C = struct('name', 'Dubaj', 'T_mean', 28.0, 'A_year', 8.5, 'A_day', 6);
        N.mean = [19.9 21.2 23.6 27.8 31.9 34.0 35.8 35.9 33.6 30.3 25.9 21.9];
        N.max  = [24.4 26.1 28.9 33.7 38.2 40.0 41.5 41.9 39.5 35.9 30.7 26.5];
        N.min  = [15.3 16.4 18.6 22.3 26.1 28.0 31.2 31.5 28.9 25.4 21.1 17.4];
        N.src  = 'NOAA, Dubai International Airport, 1991-2020';
    otherwise
        error('climate_profile:unknown', 'Nieznany klimat: %s', name);
end
C.key = lower(name);
C.normals = N;
switch lower(source)
    case 'sinus'
        C.source = 'sinus';
    case 'normy'
        C.source = 'normy';
        C.T_month = N.mean;
        C.A_month = (N.max - N.min)/2;
        C.T_mean = mean(N.mean);
        C.name = [C.name ' (normy 1991-2020)'];
    otherwise
        error('climate_profile:source', 'Nieznane źródło klimatu: %s', source);
end
end
