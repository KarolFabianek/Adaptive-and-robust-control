function [X, ok] = riccati_care(A, S, Q)
%RICCATI_CARE  Stabilizujące rozwiązanie równania A'X + XA - XSX + Q = 0.
%
%   Rozwiązanie wyznacza podprzestrzeń niezmiennicza macierzy Hamiltona
%   H = [A, -S; -Q, -A'] dla wartości własnych z ujemną częścią rzeczywistą.
%   Dla LQR S = B R^-1 B'. Dla H-nieskończoność S = B2 R^-1 B2' - B1 B1'/gamma^2
%   nie jest dodatnio określone i rozwiązanie istnieje tylko dla gamma większej
%   od granicznej. ok = false, gdy rozwiązania stabilizującego X >= 0 nie ma.
n = size(A, 1);
H = [A, -S; -Q, -A'];
[V, e] = eig(H, 'vector');
[~, i] = sort(real(e));
i = i(1:n);
X = NaN(n); ok = false;
if max(real(e(i))) > -1e-9, return, end
X = real(V(n+1:end, i)/V(1:n, i));
X = (X + X')/2;
ok = all(isfinite(X(:))) && min(eig(X)) > -1e-9*norm(X);
end
