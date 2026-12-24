function [Tm, Ad] = climate_mean(C, day_of_year)
%CLIMATE_MEAN  Średnia dobowa temperatura otoczenia Tm [°C] i amplituda dobowa Ad [K].
%
%   Model sinusoidalny: Tm = T_mean - A_year cos(2 pi (d - 15)/365), Ad = A_day.
%   Normy klimatyczne: interpolacja liniowa wartości miesięcznych między
%   środkami miesięcy, okresowa w roku.
if isfield(C, 'T_month')
    days = [31 28 31 30 31 30 31 31 30 31 30 31];
    mid = cumsum(days) - days/2;
    x = [mid(end) - 365, mid, mid(1) + 365];
    d = mod(day_of_year, 365);
    Tm = interp1(x, C.T_month([12 1:12 1]), d);
    Ad = interp1(x, C.A_month([12 1:12 1]), d);
else
    Tm = C.T_mean - C.A_year*cos(2*pi*(day_of_year - 15)/365);
    Ad = C.A_day + 0*day_of_year;
end
end
