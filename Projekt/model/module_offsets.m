function d = module_offsets(P, Q_act, dir)
%MODULE_OFFSETS  Odchyłki temperatury modułów od średniej pakietu [K].
%
%   d = module_offsets(P, Q_act, dir)
%     Q_act  ciepło odebrane przez ciecz [W], ujemne przy grzaniu
%     dir    kierunek przepływu cieczy: 1 albo -1
%
%   Wynik to stan ustalony. Ciecz płynie szeregowo przez P.n_mod modułów
%   i nagrzewa się o Q_act/G_fluid. Przy równych stratach w modułach różnica temperatury
%   powierzchnia-ciecz jest w każdym module taka sama, więc moduł przyjmuje
%   średnią temperaturę cieczy na swoim odcinku. Odchyłki mają średnią zero,
%   dlatego model skupiony pakietu opisuje temperaturę średnią.
pos = ((1:P.n_mod) - 0.5)/P.n_mod - 0.5;
d = dir*pos*Q_act/P.G_fluid;
end
