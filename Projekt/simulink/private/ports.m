function ports(s, T)
%PORTS  Położenie portów podsystemu, wiersze T: nazwa, x, y środka.
for k = 1:size(T, 1), set_param([s '/' T{k, 1}], 'Position', [T{k, 2} T{k, 3}-7 T{k, 2}+30 T{k, 3}+7]); end
end
