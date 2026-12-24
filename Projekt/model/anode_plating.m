function [phi_an, f_pl] = anode_plating(P, soc, I_cell, R_an)
%ANODE_PLATING  Potencjał anody względem Li/Li+ [V] i udział prądu w litowaniu [-].
%   phi_an = U_an(SOC) - I R_an. Poniżej 0 V część prądu ładowania osadza
%   lit, proporcjonalnie do nadpotencjału, najwyżej f_pl_max.
phi_an = anode_ocp(P, soc) - max(I_cell, 0)*R_an;
f_pl = 0;
if I_cell > 0 && phi_an < 0
    f_pl = min(P.f_pl_max, P.k_pl*(-phi_an));
end
end
