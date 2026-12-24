function Ta = ambient_temp(C, day_of_year, hour, dT)
%AMBIENT_TEMP  Temperatura otoczenia [°C] dla klimatu C (climate_profile).
%   dT to opcjonalne przesunięcie, na przykład +2 K w analizie odporności.
if nargin < 4, dT = 0; end
[Tm, Ad] = climate_mean(C, day_of_year);
Ta = Tm + Ad.*cos(2*pi*(hour - 15)/24) + dT;
end
