function [K, X, n, dX] = riccati_dare(A, B, Q, R, tol)
%RICCATI_DARE  Dyskretny regulator LQR metodą iteracji równania Riccatiego.
%
%   [K, X, n, dX] = riccati_dare(A, B, Q, R)
%     K    wzmocnienie sprzężenia od stanu, u(k) = -K x(k)
%     X    rozwiązanie równania DARE
%     n    liczba iteracji, dX norma zmiany X w kolejnych krokach
%   Rekursja wstecz z programowania dynamicznego (zasada Bellmana):
%     K = (R + B'XB)^-1 B'XA,   X = Q + A'XA - A'XB K
if nargin < 5, tol = 1e-12; end
X = Q; dX = zeros(1, 2e5);
for n = 1:numel(dX)
    K = (R + B'*X*B)\(B'*X*A);
    Xn = Q + A'*X*A - A'*X*B*K;
    Xn = (Xn + Xn')/2;
    dX(n) = norm(Xn - X, 'fro')/norm(Xn, 'fro');
    X = Xn;
    if dX(n) < tol, break, end
end
dX = dX(1:n);
K = (R + B'*X*B)\(B'*X*A);
end
