function [z, info] = qp_ipm(H, g, A, b)
%QP_IPM  Programowanie kwadratowe metodą punktu wewnętrznego.
%
%   [z, info] = qp_ipm(H, g, A, b) rozwiązuje zadanie
%       min 0,5 z'Hz + g'z   przy   A z <= b,
%   gdzie H jest dodatnio określona. Algorytm pierwotno-dualny
%   predyktor-korektor Mehrotry (Nocedal i Wright 2006, rozdz. 16.6).
%
%   info.iter  liczba iteracji
%   info.kkt   największa reszta warunków Karusha-Kuhna-Tuckera
%   info.lam   mnożniki Lagrange'a ograniczeń
%   info.ok    true, gdy reszta jest mniejsza od tolerancji
m = numel(b);
w = max(1, max(abs(A), [], 2)); A = A./w; b = b./w;     % wyrównanie skali wierszy
z = zeros(size(g));
s = max(b - A*z, 1); lam = ones(m, 1);
tol = 1e-7; scale = 1 + max(abs(g));
for iter = 1:60
    rd = H*z + g + A'*lam;
    rp = A*z + s - b;
    mu = s'*lam/m;
    kkt = max([norm(rd, inf)/scale, norm(rp, inf), max(s.*lam)]);
    if kkt < tol, break, end
    d = lam./s;
    M = H + A'*(d.*A);
    [L, p] = chol(M, 'lower');
    if p > 0      % utrata dodatniej określoności przez zaokrąglenia
        [L, p] = chol(M + 1e-12*max(diag(M))*eye(size(M)), 'lower');
        if p > 0, break, end
    end
    % Predyktor: kierunek afiniczny
    [~, ds, dl] = direction(L, A, d, s, lam, rd, rp, s.*lam);
    a = step_length(s, ds, lam, dl);
    sig = ((s + a*ds)'*(lam + a*dl)/(m*mu))^3;
    % Korektor z centrowaniem
    [dz, ds, dl] = direction(L, A, d, s, lam, rd, rp, s.*lam + ds.*dl - sig*mu);
    a = 0.99*step_length(s, ds, lam, dl);
    z = z + a*dz; s = s + a*ds; lam = lam + a*dl;
end
info = struct('iter', iter, 'kkt', kkt, 'lam', lam./w, 'ok', kkt < 1e-6);
end

function [dz, ds, dl] = direction(L, A, d, s, lam, rd, rp, rc)
r = -rd - A'*(d.*rp - rc./s);
dz = L'\(L\r);
ds = -rp - A*dz;
dl = -(rc + lam.*ds)./s;
end

function a = step_length(s, ds, lam, dl)
a = min([1; -s(ds < 0)./ds(ds < 0); -lam(dl < 0)./dl(dl < 0)]);
end
