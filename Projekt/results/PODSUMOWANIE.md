# Podsumowanie wyników (wygenerowane przez run_all.m, 2026-12-31 13:35, MATLAB R2026b)

Testy poprawności: wszystkie zaliczone

## E05. SOH po 10 latach [%]

| klimat | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---|---:|---:|---:|---:|---:|
| opole | 83,6 | 87,3 | 89,3 | 89,1 | 89,1 |
| madryt | 79,9 | 83,4 | 86,1 | 85,6 | 85,6 |
| dubaj | 64,4 | 68,8 | 76,4 | 80,5 | 81,5 |

## Spełnienie wymagań (E05)

Wymagania: SOH co najmniej 80% po 10 latach, rdzeń poniżej 40°C w pracy, brak litowania anody.

| klimat | strategia | SOH po 10 latach | Tc,max w pracy | litowanie | wszystkie wymagania |
|---|---|---:|---:|---:|---|
| opole | STD-100 | 83,6% | 34,6 °C | 3,59 p.p. | nie |
| opole | STD-90 | 87,3% | 35,0 °C | 1,12 p.p. | nie |
| opole | LIFE | 89,3% | 32,6 °C | 0,00 p.p. | tak |
| opole | LIFE-ADAPT | 89,1% | 32,5 °C | 0,00 p.p. | tak |
| opole | LIFE-PRO | 89,1% | 32,5 °C | 0,00 p.p. | tak |
| madryt | STD-100 | 79,9% | 35,3 °C | 1,52 p.p. | nie |
| madryt | STD-90 | 83,4% | 35,4 °C | 0,21 p.p. | nie |
| madryt | LIFE | 86,1% | 32,8 °C | 0,00 p.p. | tak |
| madryt | LIFE-ADAPT | 85,6% | 32,7 °C | 0,00 p.p. | tak |
| madryt | LIFE-PRO | 85,6% | 32,7 °C | 0,00 p.p. | tak |
| dubaj | STD-100 | 64,4% | 41,6 °C | 0,00 p.p. | nie |
| dubaj | STD-90 | 68,8% | 41,6 °C | 0,00 p.p. | nie |
| dubaj | LIFE | 76,4% | 41,5 °C | 0,00 p.p. | nie |
| dubaj | LIFE-ADAPT | 80,5% | 41,5 °C | 0,00 p.p. | nie |
| dubaj | LIFE-PRO | 81,5% | 33,0 °C | 0,00 p.p. | tak |

## E06. Monte Carlo, Madryt: odsetek pakietów z SOH co najmniej 80%

| strategia | średnie SOH | odchylenie standardowe | minimum | spełnia wymaganie |
|---|---:|---:|---:|---:|
| STD-90 | 82,4% | 3,95 p.p. | 71,4% | 76% |
| LIFE | 86,1% | 3,16 p.p. | 78,4% | 94% |
| LIFE-ADAPT | 85,7% | 2,86 p.p. | 79,8% | 98% |

## E02. Szybkie ładowanie od 20 do 80% SOC: czas [min] i Tc,max [°C]

| strategia | 0°C | 25°C | 35°C |
|---|---|---|---|
| CC | 22,6 min, 30,7 °C | 22,6 min, 39,4 °C | 22,6 min, 45,1 °C |
| PI | 22,6 min, 32,1 °C | 22,6 min, 35,4 °C | 22,6 min, 36,6 °C |
| GS | 22,6 min, 32,0 °C | 22,6 min, 34,8 °C | 22,6 min, 36,6 °C |
| GS-SAFE | 22,6 min, 30,5 °C | 22,6 min, 32,2 °C | 22,6 min, 36,4 °C |
| STD-90 | 46,7 min, 22,3 °C | 22,7 min, 35,3 °C | 22,7 min, 36,3 °C |
| LIFE | 21,7 min, 31,5 °C | 21,0 min, 32,2 °C | 21,1 min, 32,3 °C |

## E09. Porównanie modelu Simulink ze skryptem MATLAB

Liczba kroków: 1544 i 1544, największa różnica Tc: 5,02e-07 K, największa różnica prądu: 0,00e+00 A

## E10. Stabilność odporna pętli chłodzenia

| regulator | wspólna funkcja Lapunowa | gwarantowany zanik [1/s] |
|---|---|---:|
| PI | istnieje | 1,41e-04 |
| GS | istnieje | 1,05e-04 |

## E11. Ochrona baterii na postoju

| klimat | strategia | SOH po 10 latach | Tc,max w pracy | miesiące powyżej 40°C |
|---|---|---:|---:|---:|
| opole | LIFE-ADAPT | 89,1% | 32,5 °C | 0 |
| opole | LIFE-PRO | 89,1% | 32,5 °C | 0 |
| madryt | LIFE-ADAPT | 85,6% | 32,7 °C | 0 |
| madryt | LIFE-PRO | 85,6% | 32,7 °C | 0 |
| dubaj | LIFE-ADAPT | 80,5% | 41,5 °C | 30 |
| dubaj | LIFE-PRO | 81,5% | 33,0 °C | 0 |

## E13. Czas do 80% SOH [lata]

| klimat | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---|---:|---:|---:|---:|---:|
| opole | 13,0 | 19,4 | ponad 25 | ponad 25 | ponad 25 |
| madryt | 9,9 | 13,5 | 17,7 | 16,7 | 16,7 |
| dubaj | 4,1 | 5,1 | 7,7 | 10,5 | 11,6 |

## E15. Awaria chłodzenia, 200 losowych przypadków

| układ | średnia Tc,max | najwyższa Tc,max | powyżej 40°C | mediana czasu | najdłuższy czas |
|---|---:|---:|---:|---:|---:|
| GS | 39,2 °C | 47,6 °C | 34% | 22,7 min | 22,7 min |
| GS-SAFE | 36,5 °C | 39,6 °C | 0% | 22,7 min | 36,2 min |
| SMC | 35,3 °C | 39,5 °C | 0% | 22,7 min | 34,2 min |
| ADAPT | 34,7 °C | 36,2 °C | 0% | 23,4 min | 49,2 min |

Wykryte awarie: 96%, mediana czasu wykrycia: 70 s, fałszywe alarmy w sprawnych pakietach: 5,0%

## E16. Pomiar pojemności w BMS, LIFE-ADAPT w Dubaju

| pomiar | błąd czujnika prądu | rzeczywisty SOH po 10 latach | SOH według BMS |
|---|---:|---:|---:|
| idealny | - | 80,5% | 80,4% |
| BMS | -2% | 80,9% | 78,8% |
| BMS | -1% | 80,8% | 79,5% |
| BMS | 0% | 80,5% | 80,1% |
| BMS | +1% | 80,2% | 80,5% |
| BMS | +2% | 79,6% | 80,8% |

## E17. Starzenie kalendarzowe jak w źródle (k_cal/0,62): SOH po 10 latach

| klimat | strategia | model projektu | wariant pesymistyczny |
|---|---|---:|---:|
| madryt | STD-90 | 83,4% | 78,5% |
| madryt | LIFE-ADAPT | 85,6% | 81,9% |
| madryt | LIFE-PRO | 85,6% | 81,9% |
| dubaj | STD-90 | 68,8% | 56,9% |
| dubaj | LIFE-ADAPT | 80,5% | 74,2% |
| dubaj | LIFE-PRO | 81,5% | 75,9% |

## E18. Pakiet z 4 modułów chłodzonych szeregowo

Szybkie ładowanie przy 35°C, 20 l/min: różnica temperatur modułów 2,6 K, z rewersją przepływu co 120 s 0,8 K.

| klimat | strategia | model skupiony | 4 moduły | 4 moduły, rewersja | rdzeń najcieplejszego modułu |
|---|---|---:|---:|---:|---:|
| madryt | STD-90 | 83,4% | 83,4% | 83,4% | 35,7°C |
| madryt | LIFE-ADAPT | 85,6% | 85,5% | 85,6% | 33,8°C |
| madryt | LIFE-PRO | 85,6% | 85,5% | 85,6% | 33,8°C |
| dubaj | STD-90 | 68,8% | 68,7% | 68,8% | 41,6°C |
| dubaj | LIFE-ADAPT | 80,5% | 80,3% | 80,5% | 41,6°C |
| dubaj | LIFE-PRO | 81,5% | 81,4% | 81,5% | 33,8°C |

## E19. Doby reprezentatywne i symulacja każdego dnia: SOH po 10 latach

| klimat | strategia | doby reprezentatywne | każdy dzień | różnica |
|---|---|---:|---:|---:|
| opole | STD-90 | 87,33% | 87,31% | -0,02 p.p. |
| opole | LIFE-ADAPT | 89,09% | 89,02% | -0,07 p.p. |
| opole | LIFE-PRO | 89,09% | 89,02% | -0,07 p.p. |
| madryt | STD-90 | 83,44% | 83,42% | -0,01 p.p. |
| madryt | LIFE-ADAPT | 85,57% | 85,49% | -0,09 p.p. |
| madryt | LIFE-PRO | 85,57% | 85,49% | -0,09 p.p. |
| dubaj | STD-90 | 68,82% | 68,78% | -0,04 p.p. |
| dubaj | LIFE-ADAPT | 80,50% | 80,42% | -0,08 p.p. |
| dubaj | LIFE-PRO | 81,52% | 81,47% | -0,05 p.p. |

## E20. Model klimatu na tle norm 1991-2020

| klimat | źródło norm | średnia roczna: normy | średnia roczna: model | RMSE średnich miesięcznych |
|---|---|---:|---:|---:|
| opole | IMGW-PIB, Opole, 1991-2020 | 9,57 °C | 8,45 °C | 1,19 K |
| madryt | AEMET, Madrid Retiro, 1991-2020 | 15,42 °C | 14,96 °C | 1,31 K |
| dubaj | NOAA, Dubai International Airport, 1991-2020 | 28,48 °C | 27,96 °C | 1,13 K |

| klimat | strategia | SOH, sinusoida | SOH, normy | różnica |
|---|---|---:|---:|---:|
| opole | STD-90 | 87,33% | 87,27% | -0,06 p.p. |
| opole | LIFE-ADAPT | 89,09% | 88,63% | -0,46 p.p. |
| opole | LIFE-PRO | 89,09% | 88,63% | -0,46 p.p. |
| madryt | STD-90 | 83,44% | 83,28% | -0,15 p.p. |
| madryt | LIFE-ADAPT | 85,57% | 85,25% | -0,32 p.p. |
| madryt | LIFE-PRO | 85,57% | 85,25% | -0,32 p.p. |
| dubaj | STD-90 | 68,82% | 68,37% | -0,45 p.p. |
| dubaj | LIFE-ADAPT | 80,50% | 80,34% | -0,16 p.p. |
| dubaj | LIFE-PRO | 81,52% | 81,28% | -0,25 p.p. |

## E22. Model Simulink ze standardowych bloków i skrypt MATLAB

| strategia | otoczenie | dojazd | czas: bloki i skrypt | Tc,max: bloki i skrypt | φ_min: bloki i skrypt | litowanie: bloki i skrypt | utrata w sesji: bloki i skrypt |
|---|---:|---:|---:|---:|---:|---:|---:|
| LIFE | 0 °C | 0 min | 25,72 i 25,73 min | 31,39 i 31,39 °C | 14,3 i 14,3 mV | 0,0 i 0,0 ppm | 74,8 i 74,8 ppm |
| LIFE | 25 °C | 0 min | 21,00 i 21,00 min | 32,16 i 32,16 °C | 52,6 i 52,7 mV | 0,0 i 0,0 ppm | 113,3 i 113,4 ppm |
| LIFE | 35 °C | 0 min | 21,00 i 21,00 min | 35,13 i 35,13 °C | 51,0 i 51,1 mV | 0,0 i 0,0 ppm | 129,2 i 129,2 ppm |
| STD-90 | 0 °C | 0 min | 67,44 i 67,47 min | 15,00 i 15,00 °C | -8,0 i -8,0 mV | 40,0 i 39,9 ppm | 47,9 i 47,8 ppm |
| LIFE | -10 °C | 15 min | 21,84 i 21,85 min | 31,26 i 31,26 °C | 11,2 i 11,2 mV | 0,0 i 0,0 ppm | 97,5 i 97,5 ppm |
| LIFE | 0 °C | 15 min | 21,71 i 21,72 min | 31,53 i 31,53 °C | 50,9 i 51,0 mV | 0,0 i 0,0 ppm | 108,2 i 108,2 ppm |
| LIFE | 35 °C | 15 min | 21,11 i 21,12 min | 32,30 i 32,31 °C | 52,7 i 52,8 mV | 0,0 i 0,0 ppm | 129,8 i 129,8 ppm |
| STD-90 | 0 °C | 15 min | 46,65 i 46,67 min | 22,27 i 22,27 °C | -5,0 i -5,0 mV | 46,8 i 46,9 ppm | 64,8 i 64,8 ppm |

## E23. Front Pareto parametrów szybkiego ładowania (dojazd 15 min, od 20 do 80% SOC)

Siatka 144 nastaw: limit prądu, margines potencjału anody, Tref ładowania, podgrzewanie przed ładowaniem.

| otoczenie | dopuszczalne | LIFE: czas i utrata | front przy czasie LIFE | STD-90: czas, utrata, litowanie |
|---:|---:|---:|---:|---:|
| 0 °C | 132 z 144 | 21,7 min, 108 ppm | 78 ppm | 46,7 min, 65 ppm, 47 ppm |
| 25 °C | 144 z 144 | 21,0 min, 122 ppm | 102 ppm | 22,7 min, 139 ppm, 0 ppm |
| 35 °C | 144 z 144 | 21,1 min, 130 ppm | 113 ppm | 22,7 min, 168 ppm, 0 ppm |

| klimat | LIFE-PRO | LIFE-PRO z nastawami z frontu | różnica | energia układu termicznego |
|---|---:|---:|---:|---:|
| opole | 89,09% | 89,68% | +0,59 p.p. | 19 i 13 kWh/rok |
| madryt | 85,57% | 86,04% | +0,47 p.p. | 16 i 13 kWh/rok |
| dubaj | 81,52% | 81,74% | +0,22 p.p. | 458 i 454 kWh/rok |

## E24. Regulatory chłodzenia w próbie stanowiskowej

Skoki strat od 1 do 3 kW, zmiana Tref z 30 na 27°C, awaria 40% chłodzenia. Najgorszy wynik dotyczy 200 losowych pakietów.

| regulator | RMS uchybu | największy uchyb po skoku strat | po awarii | najgorszy pakiet | zmienność u na godzinę | najgorszy zapas opóźnienia |
|---|---:|---:|---:|---:|---:|---:|
| PI | 2,38 K | 3,85 K | 1,29 K | 5,62 K | 0,5 | 803 s |
| GS | 1,88 K | 3,19 K | 0,89 K | 4,87 K | 2,4 | 588 s |
| GS-FF | 0,83 K | 1,35 K | 0,94 K | 2,82 K | 1,9 | - |
| LQI | 0,16 K | 0,62 K | 0,20 K | 1,12 K | 32,0 | 51 s |
| H∞ | 0,18 K | 0,55 K | 0,09 K | 1,06 K | 180,0 | 12 s |
| SMC | 0,03 K | 0,21 K | 0,20 K | 0,81 K | 167,6 | - |
| MRAC | 0,15 K | 0,60 K | 0,13 K | 1,01 K | 38,4 | - |

Model Simulink ze standardowych bloków: największa różnica Tc względem skryptu 0,009 K.

## E25. Pętla SOH przez 10 lat w Simulinku ze standardowych bloków

| klimat | strategia | SOH: bloki i skrypt | największa różnica SOH | Tc,max: bloki i skrypt |
|---|---|---:|---:|---:|
| opole | STD-90 | 87,33 i 87,33% | 0,04 p.p. | 35,0 i 35,0 °C |
| opole | LIFE-ADAPT | 89,08 i 89,09% | 0,01 p.p. | 32,5 i 32,5 °C |
| opole | LIFE-PRO | 89,08 i 89,09% | 0,01 p.p. | 32,5 i 32,5 °C |
| madryt | STD-90 | 83,42 i 83,44% | 0,02 p.p. | 35,3 i 35,4 °C |
| madryt | LIFE-ADAPT | 85,56 i 85,57% | 0,01 p.p. | 32,7 i 32,7 °C |
| madryt | LIFE-PRO | 85,56 i 85,57% | 0,01 p.p. | 32,7 i 32,7 °C |
| dubaj | STD-90 | 68,83 i 68,82% | 0,03 p.p. | 41,6 i 41,6 °C |
| dubaj | LIFE-ADAPT | 80,50 i 80,50% | 0,04 p.p. | 41,5 i 41,5 °C |
| dubaj | LIFE-PRO | 81,51 i 81,52% | 0,04 p.p. | 33,0 i 33,0 °C |

Starzenie różne od modelu, Dubaj, SOH po 10 latach:

| starzenie | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---:|---:|---:|---:|---:|
| 70% | 78,1% | 83,5% | 82,0% | 82,9% |
| 80% | 75,0% | 81,1% | 82,5% | 82,3% |
| 90% | 71,9% | 78,8% | 82,0% | 82,6% |
| 100% | 68,8% | 76,4% | 80,5% | 81,5% |
| 110% | 65,8% | 74,1% | 78,8% | 80,0% |
| 120% | 62,7% | 71,8% | 76,9% | 78,3% |
| 130% | 59,7% | 69,4% | 75,4% | 76,7% |

## E26. Estymacja SOC

Symulacja: 100 losowych przejazdów z błędami czujników i modelu. Pomiary: ogniwo NASA B0005, start z błędem −20 p.p.

| estymator | RMSE, symulacja: średnia i najgorsza | RMSE, NASA: średnia i najgorsza |
|---|---:|---:|
| CC | 9,02 i 19,63 p.p. | 19,69 i 22,91 p.p. |
| EKF | 0,70 i 1,90 p.p. | 3,77 i 9,79 p.p. |
| EKF-AR | 0,34 i 0,72 p.p. | 1,75 i 3,80 p.p. |

Błąd RMS mnożnika rezystancji: 1,2%, przesunięcia czujnika prądu: 0,14 A.

Model Simulink ze standardowych bloków: największa różnica estymaty SOC względem skryptu 1,3e-13 p.p.

## E27. Sterowanie predykcyjne szybkim ładowaniem (od 20 do 80% SOC, bez dojazdu)

| stacja | otoczenie | LIFE: czas, energia, utrata | MPC: czas, energia, utrata |
|---:|---:|---:|---:|
| 300 A | -20 °C | 38,8 min, 2,45 kWh, 61 ppm | 39,0 min, 2,43 kWh, 57 ppm |
| 300 A | -10 °C | 31,7 min, 1,73 kWh, 67 ppm | 32,0 min, 1,70 kWh, 62 ppm |
| 300 A | 0 °C | 25,7 min, 1,10 kWh, 75 ppm | 26,0 min, 1,04 kWh, 70 ppm |
| 300 A | 10 °C | 21,9 min, 0,61 kWh, 88 ppm | 22,0 min, 0,52 kWh, 80 ppm |
| 300 A | 25 °C | 21,0 min, 0,42 kWh, 113 ppm | 21,0 min, 0,46 kWh, 100 ppm |
| 300 A | 35 °C | 21,0 min, 0,70 kWh, 129 ppm | 21,0 min, 0,72 kWh, 121 ppm |
| 500 A | -20 °C | 34,1 min, 2,58 kWh, 152 ppm | 34,0 min, 2,74 kWh, 167 ppm |
| 500 A | -10 °C | 26,6 min, 1,87 kWh, 169 ppm | 26,5 min, 2,02 kWh, 182 ppm |
| 500 A | 0 °C | 20,1 min, 1,24 kWh, 197 ppm | 20,0 min, 1,39 kWh, 208 ppm |
| 500 A | 10 °C | 15,6 min, 0,77 kWh, 232 ppm | 15,5 min, 0,88 kWh, 239 ppm |
| 500 A | 25 °C | 13,7 min, 0,59 kWh, 291 ppm | 14,0 min, 0,60 kWh, 287 ppm |
| 500 A | 35 °C | 14,9 min, 0,72 kWh, 293 ppm | 15,0 min, 0,72 kWh, 287 ppm |

## E28. Limit potencjału anody przy nieznanej rezystancji, 200 losowych sesji

| limit | sesje z potencjałem poniżej 0 V | najmniejszy potencjał | średnie litowanie | mediana czasu |
|---|---:|---:|---:|---:|
| STD-90 | 34,5% | -44,4 mV | 128 ppm | 54,1 min |
| LIFE | 28,5% | -54,3 mV | 61 ppm | 21,9 min |
| LIFE-ROB | 0,0% | 10,0 mV | 0 ppm | 23,1 min |
| LIFE-ADR | 0,0% | 14,9 mV | 0 ppm | 22,4 min |
| MPC-ADR | 0,0% | 14,9 mV | 0 ppm | 23,0 min |
| wzorzec | 0,0% | 9,8 mV | 0 ppm | 21,9 min |

## Macierz wymagań (10 lat)

W1: SOH ≥ 80%. W2: czas do 80% SOH ≥ 10 lat. W3: strata z litowania < 0,05 p.p. W4: T_c,max < 40 °C.

| strategia | Opole | Madryt | Dubaj |
|---|---|---|---|
| STD-100 | niespełnione: W3 | niespełnione: W1, W2, W3 | niespełnione: W1, W2, W4 |
| STD-90 | niespełnione: W3 | niespełnione: W3 | niespełnione: W1, W2, W4 |
| LIFE | spełnione | spełnione | niespełnione: W1, W2, W4 |
| LIFE-ADAPT | spełnione | spełnione | niespełnione: W4 |
| LIFE-PRO | spełnione | spełnione | spełnione |

## E21. Szybkie ładowanie od 10 do 80% przy 25°C na tle samochodów seryjnych

Dane samochodów: szacunki EV Database.

| pojazd | pojemność użytkowa | czas | moc średnia | średni C-rate |
|---|---:|---:|---:|---:|
| model STD-90 | 60,5 kWh | 26,2 min | 104 kW | 1,72C |
| model LIFE | 60,5 kWh | 24,5 min | 111 kW | 1,84C |
| MG4 Electric 64 kWh | 61,7 kWh | 25,0 min | 107 kW | 1,73C |
| CUPRA Born 58 kWh | 58,0 kWh | 34,0 min | 75 kW | 1,29C |
| Tesla Model 3 RWD (2025) | 60,0 kWh | 24,0 min | 110 kW | 1,83C |
