function s = num_pl(x, n)
%NUM_PL  Liczba jako tekst z przecinkiem dziesiętnym i n miejscami po przecinku.
%   num_pl(81.32, 1) zwraca '81,3'.
s = strrep(sprintf(['%.' num2str(n) 'f'], x), '.', ',');
end
