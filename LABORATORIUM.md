# Ćwiczenia laboratoryjne

Sterowanie ładowaniem i temperaturą baterii pojazdu elektrycznego z ograniczeniem starzenia.

Siedem ćwiczeń w folderze `Projekt/lab/`. Każde ćwiczenie jest skryptem MATLAB podzielonym na sekcje `%%`, uruchamianym sekcja po sekcji skrótem **Ctrl+Enter** (*Run Section*). Na końcu każdego pliku są zadania do samodzielnego wykonania. Wydruki poniżej pochodzą z uruchomienia w MATLAB R2026b z Simulinkiem.

**Przygotowanie:** w MATLAB-ie ustaw folder bieżący na `Projekt` albo `Projekt/lab`. Skrypty same dodają potrzebne ścieżki.

| Lab | Plik | Temat | Związek z przedmiotem |
|---|---|---|---|
| 1 | `lab1_model_obiektu.m` | model pakietu 96s50p, odpowiedź skokowa, bieguny, wzmocnienie dQ/du zależne od punktu pracy | identyfikacja obiektu, linearyzacja |
| 2 | `lab2_regulator_pi_gs.m` | regulatory PI i GS w trzech temperaturach, harmonogram Kp(ρ), pulsacja odcięcia | **sterowanie adaptacyjne (gain scheduling)** |
| 3 | `lab3_ladowanie_i_anoda.m` | ładowanie CC-CV, limit prądu z potencjału anody, podgrzewanie, aktywne ograniczenia | sterowanie z ograniczeniami, nadzór |
| 4 | `lab4_trwalosc_10_lat.m` | 10 lat eksploatacji, pętla SOH (RLS i PI), wpływ klimatu | **adaptacja z estymacją (RLS), odporność** |
| 5 | `lab5_simulink.m` | dwa modele Simulink (bloki MATLAB Function i same standardowe bloki), blok Scope, porównanie ze skryptem | implementacja w Simulinku |
| 6 | `lab6_regulatory.m` | synteza LQI, H∞ i MRAC, wpływ wag, granica odporności, szybkość adaptacji, porównanie siedmiu regulatorów | **sterowanie optymalne, odporne i adaptacyjne** |
| 7 | `lab7_estymacja_i_mpc.m` | estymacja SOC i rezystancji filtrem Kalmana, odporny i adaptacyjny limit anody, sterowanie predykcyjne | **estymacja stanu, odporność, adaptacja, MPC** |

## Lab 1. Model obiektu

**Przebieg:** obliczenie parametrów pakietu, odpowiedź temperatury rdzenia na prąd 300 A bez chłodzenia i z chłodzeniem, bieguny modelu cieplnego.

**Wynik w Command Window:**

```
Pakiet: 345.6 V, 175 Ah, 60.48 kWh, R = 53.76 mOhm
Pojemności cieplne: Cc = 157.6 kJ/K, Cs = 49.8 kJ/K
Po 60 min: Tc = 61.7 °C bez chłodzenia, 35.8 °C z chłodzeniem
rho =  5 K: dQ/du = Gcool rho =  2350 W
rho = 10 K: dQ/du = Gcool rho =  4700 W
rho = 17 K: dQ/du = Gcool rho =  7990 W
Bieguny: -4.40e-02 i -1.20e-04 1/s, stałe czasowe 22.7 s i 2.32 h
```

Szybki biegun (22,7 s) opisuje wymianę ciepła między rdzeniem a powierzchnią, wolny (2,3 h) stygnięcie całego pakietu do otoczenia.

**Wniosek:** wzmocnienie elementu wykonawczego zmienia się 3,4 raza w zakresie pracy. To uzasadnia zastosowanie gain schedulingu.

## Lab 2. Regulatory PI i GS

**Przebieg:** wykres harmonogramu k(ρ) = 17/ρ w granicach od 1 do 3, porównanie PI i GS przy ładowaniu od 25 do 80% SOC w 15, 25 i 35°C, pulsacja odcięcia pętli otwartej bez Control System Toolbox.

**Wynik w Command Window:**

```
   Ta     Tc,max PI    Tc,max GS    różnica
   15°C     34.11 °C     33.73 °C   -0.37 K
   25°C     35.29 °C     34.71 °C   -0.58 K
   35°C     36.17 °C     35.92 °C   -0.25 K

  rho    wc PI [mrad/s]   wc GS [mrad/s]
   6 K        0.88             2.67
  10 K        1.53             2.67
  17 K        2.67             2.67
```

**Wniosek:** przy 35°C (punkt projektowy) regulatory działają podobnie. Przy 15 i 25°C GS utrzymuje rdzeń chłodniejszy o 0,4 do 0,6 K. Przy ρ = 6 K pętla z PI jest trzy razy wolniejsza (0,88 mrad/s), a GS zachowuje pulsację odcięcia z punktu projektowego. Skrypt podaje pierwszy punkt siatki z |L| < 1, a eksperyment E03 interpoluje i daje 2,61 mrad/s.

## Lab 3. Parametry ładowania i litowanie anody

**Przebieg:** największy prąd ładowania bez litowania w funkcji temperatury, porównanie typowego BMS (STD-90) ze strategią LIFE przy 0°C, udział poszczególnych ograniczeń prądu.

**Wynik w Command Window:**

```
T = -10°C, SOC 80%:  I_max = 0.13C  (22 A na pakiet)
T =   0°C, SOC 80%:  I_max = 0.29C  (51 A na pakiet)
T =  10°C, SOC 80%:  I_max = 0.64C  (111 A na pakiet)
T =  25°C, SOC 80%:  I_max = 1.85C  (324 A na pakiet)
T =  35°C, SOC 80%:  I_max = 3.56C  (624 A na pakiet)

STD_90: 46.7 min, phi_min =  -5.0 mV, litowanie   47 ppm
LIFE:   21.7 min, phi_min =  51.0 mV, litowanie    0 ppm, podgrzewanie 1.23 kWh
ograniczenie bazowe     aktywne przez 100.0% czasu ładowania
ograniczenie profil     aktywne przez   0.0% czasu ładowania
ograniczenie termiczne  aktywne przez   0.0% czasu ładowania
ograniczenie tablica    aktywne przez   0.0% czasu ładowania
ograniczenie anoda      aktywne przez   0.0% czasu ładowania
ograniczenie CV         aktywne przez   0.0% czasu ładowania
```

**Wniosek:** tablica typowego BMS (0,3C przy 0°C) nie wystarcza przy wysokim SOC i anoda lekko się lituje. LIFE podgrzewa pakiet w drodze do ładowarki, więc przez całe ładowanie działa tylko ograniczenie bazowe 300 A. Limit anody włącza się, gdy podgrzewanie jest słabsze (zadanie Z1).

## Lab 4. Trwałość i pętla adaptacyjna

**Przebieg:** symulacja 10 lat dla pięciu strategii, przebieg poziomu ochrony λ(t) i docelowego SOC ładowania AC.

**Wynik w Command Window (Dubaj):**

```
STD_100    SOH po 10 latach  64.4%, straty: kalendarzowe 22.2, cykliczne 13.4, litowanie 0.0 p.p., energia BTMS   29 kWh/rok
STD_90     SOH po 10 latach  68.8%, straty: kalendarzowe 20.2, cykliczne 11.0, litowanie 0.0 p.p., energia BTMS   31 kWh/rok
LIFE       SOH po 10 latach  76.4%, straty: kalendarzowe 14.7, cykliczne  8.9, litowanie 0.0 p.p., energia BTMS  167 kWh/rok
LIFE_ADAPT SOH po 10 latach  80.5%, straty: kalendarzowe 11.8, cykliczne  7.7, litowanie 0.0 p.p., energia BTMS  417 kWh/rok
LIFE_PRO   SOH po 10 latach  81.5%, straty: kalendarzowe 10.7, cykliczne  7.8, litowanie 0.0 p.p., energia BTMS  458 kWh/rok
```

**Wniosek:** w gorącym klimacie wymaganie 80% spełniają tylko strategie z pętlą adaptacyjną, kosztem energii chłodzenia. Chłodzenie na postoju w LIFE-PRO dodaje 1,0 p.p. za 41 kWh/rok. W Opolu i Madrycie pętla sama łagodzi ochronę, λ spada do 0.

## Lab 5. Simulink

**Przebieg:** sekcje 1 do 4 budują model `btms_life_simulink.slx` (bloki MATLAB Function, harmonogram GS jako 1-D Lookup Table, stany w blokach Unit Delay) i porównują go ze skryptem. Sekcja 5 uruchamia model `btms_bloki.slx` zbudowany wyłącznie ze standardowych bloków (Integrator, Gain, Sum, Product, MinMax, Saturation, Switch, Memory, Lookup Table), całkowany w czasie ciągłym solverem ode45. Wywołanie `btms_blocks_params(Ta, 'LIFE', 1, 0)` ustawia sesję bez dojazdu, tak jak w skrypcie z sekcji 4. Czwarty argument to czas jazdy do ładowarki w sekundach (domyślnie 900). Sekcja 6 uruchamia model `btms_10_lat.slx`: pętlę SOH z estymatorem RLS i regulatorem PI, krok jednego miesiąca, także ze standardowych bloków.

**Wynik w Command Window:**

```
Simulink: 1544 kroków, 25.7 min, Tc,max = 31.39 °C
MATLAB:   25.7 min, Tc,max = 31.39 °C, największa różnica Tc = 5.0e-07 K
Bloki:    25.7 min, Tc,max = 31.39 °C, phi_min = 14.3 mV
MATLAB:   25.7 min, Tc,max = 31.39 °C, phi_min = 14.3 mV
10 lat:   SOH = 81.5 %, poziom ochrony na końcu = 1.00
```

**Wniosek:** oba modele sesji i skrypt dają te same przebiegi. Różnica rzędu 10⁻⁷ K w pierwszym modelu wynika wyłącznie z interpolacji tablicy harmonogramu. Model ze standardowych bloków jest niezależną implementacją równań z innym solverem, a mimo to czas ładowania i temperatura rdzenia są zgodne co do 0,1 min i 0,01 K. Zadania Z4 do Z6 dotyczą tego modelu: litowanie przy strategii STD-90, wpływ anti-windupu oraz sesja z 15-minutowym dojazdem przy −10°C, odczytana z bloków Display (czas ładowania, T_c,max, utrata pojemności, wskaźnik wymagania 4). Zadanie Z7 dotyczy modelu `btms_10_lat`: przy starzeniu szybszym o 20% LIFE-PRO ma w Dubaju 78,3% SOH, a LIFE bez sprzężenia 71,8%.

## Lab 6. Regulatory LQI, H∞ i MRAC

**Przebieg:** model liniowy pakietu i jego sterowalność, iteracja równania Riccatiego, dobór wagi sterowania, granica niepewności dla H∞, szybkość adaptacji MRAC i wspólna próba z awarią chłodzenia.

**Wynik w Command Window (fragment):**

```
LQI: K = [-0.690 -0.160 -0.00414], 1590 iteracji
u_max = 0.05: największy uchyb 1.16 K, zmienność sterowania 12 na godzinę
u_max = 0.25: największy uchyb 0.62 K, zmienność sterowania 32 na godzinę
u_max = 1.00: największy uchyb 0.38 K, zmienność sterowania 80 na godzinę
Niepewność +-40%: gamma_min = 0.557, gwarancja stabilności
Niepewność +-67%: gamma_min = 0.876, gwarancja stabilności
Niepewność +-90%: gamma_min = 1.077, brak gwarancji
```

**Wniosek:** waga sterowania wymienia dokładność na spokój napędu. Większa niepewność podnosi γ_min i powyżej 1 gwarancja znika, choć konkretny układ może nadal być stabilny. MRAC wymaga umiarkowanej szybkości adaptacji: zbyt mała nie nadąża za awarią, zbyt duża wywołuje drgania. Na końcu skryptu są trzy pytania.

## Lab 7. Estymacja stanu, odporny limit anody i MPC

**Przebieg:** trzy estymatory SOC przy tych samych błędach czujników, estymata przesunięcia czujnika prądu i rezystancji, strojenie niepewności początkowej, dopuszczalny błąd rezystancji anody, limit nominalny, odporny i adaptacyjny przy rezystancji większej o 30%, porównanie LIFE i MPC na mrozie, wpływ horyzontu i wagi energii.

**Wynik w Command Window (fragment):**

```
całkowanie prądu  RMSE po 10 min: 14.28 p.p.
EKF               RMSE po 10 min: 0.64 p.p.
EKF-AR            RMSE po 10 min: 0.01 p.p.
Przesunięcie czujnika: 1.98 A (prawda 2.00 A)
Mnożnik rezystancji: 1.251 (prawda 1.250)
LIFE      czas 28.2 min, potencjał anody min  -28.4 mV, litowanie 750 ppm
LIFE-ROB  czas 31.6 min, potencjał anody min   25.2 mV, litowanie 0 ppm
LIFE-ADR  czas 32.0 min, potencjał anody min   27.1 mV, litowanie 0 ppm
LIFE  czas 31.7 min, energia 1.73 kWh, utrata 67 ppm
MPC   czas 32.0 min, energia 1.70 kWh, utrata 62 ppm
horyzont  2.5 min, waga 0.1: czas 62.5 min, energia 0.74 kWh
horyzont 15.0 min, waga 0.1: czas 32.0 min, energia 1.70 kWh
```

**Wniosek:** filtr usuwa błąd początkowy i sam wyznacza błąd czujnika prądu, czego całkowanie prądu nie potrafi. Limit prądu oparty na modelu nominalnym zawodzi przy rezystancji większej o 30%. Zapas na najgorszy przypadek albo adaptacja usuwają litowanie za cenę od 3 do 4 minut na mrozie. MPC potwierdza, że proste reguły LIFE są bliskie optimum. Zbyt krótki horyzont nie widzi zysku z podgrzewania. Na końcu skryptu są trzy zadania.

## Sprawozdanie

1. Schemat układu sterowania z trzema pętlami i parametry obiektu (wzór: `Projekt/figures/schemat_ukladu.png` i `schemat_modelu.png`).
2. Lab 2: tabela Tc,max dla PI i GS, wykres harmonogramu, odpowiedzi na zadania Z1 do Z3.
3. Lab 3: przebiegi prądu, temperatury rdzenia i potencjału anody przy 0°C, zależność czasu ładowania od zapasu potencjału (Z2).
4. Lab 4: SOH po 10 latach dla wybranego klimatu, interpretacja przebiegu λ(t) i wpływ błędu czujnika prądu (Z5).
5. Lab 6: tabela uchybów siedmiu regulatorów, wpływ wagi sterowania i odpowiedzi na trzy pytania.
6. Lab 7: tabela błędów trzech estymatorów, najmniejszy potencjał anody dla trzech limitów i wpływ horyzontu MPC.
7. Wnioski: kiedy adaptacja (GS, RLS) jest konieczna, a kiedy wystarcza regulator o stałych nastawach.
