function nd = pareto_front(x, y)
%PARETO_FRONT  Punkty niezdominowane przy minimalizacji obu kryteriów.
%
%   nd = pareto_front(x, y) zwraca wektor logiczny. Punkt i jest
%   niezdominowany, gdy żaden inny punkt nie ma jednocześnie x <= x(i)
%   i y <= y(i) z co najmniej jedną nierównością ostrą.
x = x(:); y = y(:);
n = numel(x);
nd = true(n, 1);
for i = 1:n
    d = (x <= x(i) & y <= y(i)) & (x < x(i) | y < y(i));
    nd(i) = ~any(d);
end
end
