function sc = bench_scenario(theta)
%BENCH_SCENARIO  Przebieg próby stanowiskowej regulatorów chłodzenia (3 h, krok 1 s).
%
%   sc = bench_scenario(theta), theta: sprawność chłodzenia po awarii, domyślnie 0,6
%   sc.t      czas [s]
%   sc.Q      straty cieplne pakietu o rezystancji nominalnej [W]
%   sc.Tref   temperatura zadana rdzenia [°C]
%   sc.theta  sprawność chłodzenia, 1 oznacza układ sprawny
%   sc.Ta     temperatura otoczenia [°C]
%   Moc strat i temperatury dobrano tak, aby sprawny układ nie osiągał
%   nasycenia. Różnice między regulatorami wynikają wtedy z ich zasady
%   działania, a nie z braku mocy chłodzenia.
if nargin < 1, theta = 0.6; end
sc.dt = 1; sc.Ta = 25; sc.T0 = 30;
sc.t = (1:3*3600)';
m = sc.t/60;
sc.Q = 1000 + 2000*(m > 20 & m <= 60) + 500*(m > 60 & m <= 150);
sc.Tref = 30 - 3*(m > 90);
sc.theta = 1 - (1 - theta)*(m > 120);
end
