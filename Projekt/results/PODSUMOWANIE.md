# Podsumowanie wyników (wygenerowane przez run_all.m, 2026-12-24 15:24, MATLAB R2026b)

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
