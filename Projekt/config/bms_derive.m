function P = bms_derive(P)
%BMS_DERIVE  Wielkości pochodne parametrów pakietu.
%   Wywołać po każdej zmianie P, na przykład w analizie Monte Carlo.
P.Q_pack_Ah = P.np*P.Q_cell_Ah;                     % 175 Ah
P.E_pack_kWh = P.ns*P.V_nom_cell*P.Q_pack_Ah/1000;  % 60.48 kWh
P.Rn_pack = P.ns*(P.R0_ref + P.R1_ref)/P.np;        % 53.76 mOhm
P.C_total = P.ns*P.np*P.m_cell*P.cp;                % 207 kJ/K
P.Cc = P.C_frac*P.C_total;
P.Cs = (1 - P.C_frac)*P.C_total;
P.Rgas = 8.314;
% Utrata pojemności na jednostkę stresu po około 3 latach (3*365 dni, 180 cykli)
P.mpc.dQ_cal = P.k_cal*P.z_cal*(3*365)^(P.z_cal - 1);
P.mpc.dQ_cyc = P.k_cyc*P.z_cyc*180^(P.z_cyc - 1);
end
