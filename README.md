# Sterowanie ładowaniem i temperaturą baterii pojazdu elektrycznego z ograniczeniem starzenia

**Karol Fabianek, Paweł Fortuna.** Sterowanie adaptacyjne i odporne, Politechnika Opolska, WEAiI.

Czy bateria samochodu elektrycznego może po 10 latach zachować co najmniej 80% pojemności, także w upale i przy szybkim ładowaniu? Projekt odpowiada modelem pakietu 96s50p (60,5 kWh), trzema pętlami sterowania i symulacją 10 lat eksploatacji.

![Dziesięć lat w Dubaju](Projekt/figures/animacja_10_lat.gif)

## Wyniki

![Przegląd wyników](Projekt/figures/przeglad_wynikow.png)

| SOH po 10 latach | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---|---:|---:|---:|---:|---:|
| Opole, średnio 8,5°C | 83,6% | 87,3% | 89,3% | 89,1% | 89,1% |
| Madryt, średnio 15°C | 79,9% | 83,4% | 86,1% | 85,6% | 85,6% |
| Dubaj, średnio 28°C | 64,4% | 68,8% | 76,4% | 80,5% | **81,5%** |

| Strategia | Zasada działania |
|---|---|
| STD-100, STD-90 | typowy BMS, ładowanie w domu od razu do 100 albo 90% |
| LIFE | ładowanie do 79% kończone przed wyjazdem, limit prądu z potencjału anody, podgrzewanie przed szybkim ładowaniem |
| LIFE-ADAPT | LIFE z pętlą, która co miesiąc porównuje zmierzony SOH z planem i zmienia poziom ochrony |
| LIFE-PRO | LIFE-ADAPT z chłodzeniem na postoju z energii baterii |

| Wymaganie | Wynik LIFE-PRO | Typowy BMS (STD-90) |
|---|---|---|
| SOH ≥ 80% po 10 latach | 89,1 / 85,6 / 81,5% | 87,3 / 83,4 / **68,8%** |
| utrzymanie pojemności | brak litowania, w Dubaju 11,6 roku do 80% SOH | litowanie zimą, w Dubaju 5,1 roku |
| sterowanie ładowaniem | prąd z potencjału anody, CC-CV, SOC 65 do 85%, start przed wyjazdem | stała tablica prądu, SOC 90% |
| temperatura rdzenia < 40°C | najwyżej 33,0°C przez 10 lat | do 41,6°C w Dubaju |

![Macierz wymagań](Projekt/figures/macierz_wymagan.png)

Wszystkie wymagania we wszystkich trzech klimatach spełnia tylko LIFE-PRO. Szczegóły i dowody: [DOKUMENTACJA, rozdział 8](Projekt/docs/DOKUMENTACJA.md#8-spełnienie-wymagań).

## Sterowanie w trzech skalach czasu

![Struktura układu sterowania](Projekt/figures/schemat_ukladu.png)

![Model obiektu](Projekt/figures/schemat_modelu.png)

## Co wynika z projektu

**Najtańsza ochrona to niższy SOC.** Samo obniżenie celu ładowania ze 100 do 79% daje od 4,7 do 7,2 p.p. SOH. Pętla adaptacyjna dokłada 4,1 p.p. tam, gdzie jest potrzebna, czyli w Dubaju. W Opolu i Madrycie oddaje nadwyżkę trwałości jako większy zasięg.

![Wkład mechanizmów](Projekt/figures/e12_ablation.png)

**Przy SOC 80% anoda pracuje tylko około 100 mV nad potencjałem litu.** Przy 0°C bezpieczny prąd wynosi 0,29C, przy 25°C już 1,85C. Podgrzanie pakietu w drodze skraca ładowanie przy 0°C z 47 do 22 minut i eliminuje litowanie.

![Prąd ładowania bez litowania](Projekt/figures/e01_plating_map.png)

**Bateria przegrzewa się na parkingu, nie przy ładowarce.** W Dubaju rdzeń przekraczał 40°C w 30 ze 120 miesięcy, zawsze po postoju bez ładowarki. Chłodzenie z baterii zużywa około 1 p.p. SOC dziennie i utrzymuje rdzeń do 33°C.

![Ochrona na postoju](Projekt/figures/e11_parking_protection.png)

**Pętla chłodzenia jest stabilna przy dowolnie szybkich zmianach punktu pracy.** Wspólna funkcja Lapunowa istnieje dla 952 wariantów układu: ρ od 4 do 20 K, przewodności cieplne ±20%, pojemności cieplne ±10%. Zapas opóźnienia przekracza 6 minut.

![Stabilność odporna](Projekt/figures/e10_robust_stability.png)

**Sterownik sam wykrywa awarię chłodzenia.** Pompa traci 80% sprawności w piątej minucie ładowania. Estymator RLS zauważa to po 60 s z bilansu ciepła, bez dodatkowego czujnika, i dobiera prąd tak, aby rdzeń nie przekroczył 36°C. W 200 losowych awariach najwyższa temperatura wyniosła 36,2°C, z regulatorem ślizgowym 39,5°C, a bez nadzoru 47,6°C. Ceną jest dłuższe ładowanie.

![Awaria chłodzenia](Projekt/figures/e15_fault_tolerance.png)

**Sprzężenie od zmierzonego SOH kompensuje błędy modelu.** Spośród 50 pakietów o losowych parametrach wymaganie spełnia 76% z typowym BMS i 98% z pętlą adaptacyjną.

![Monte Carlo](Projekt/figures/e06_monte_carlo_madryt.png)

**Sprzężenie zwrotne jest tak dokładne jak pomiar.** BMS mierzy pojemność z ładunku zliczonego czujnikiem prądu i z dwóch odczytów OCV. Błędy losowe uśrednia estymator RLS. Czujnik zawyżający prąd o 2% sprawia jednak, że pętla „widzi” zdrowszą baterię i rzeczywisty SOH w Dubaju spada do 79,6%.

![Pomiar pojemności](Projekt/figures/e16_soh_estimation.png)

**Model starzenia sprawdzony na tle literatury.** Starzenie kalendarzowe ma kształt modelu Schmalstiega i in. (2014) w całym zakresie temperatury i SOC, na poziomie 0,62 wartości źródłowej. Typowy BMS w modelu traci od 1,3 do 2,0% pojemności rocznie w klimacie umiarkowanym, czyli nieco mniej niż w danych flotowych Geotab (1,8% w 2024 i 2,3% w 2026 rocznie). W upale model jest bardziej pesymistyczny niż flota. Przy starzeniu jak w źródle przewaga LIFE-ADAPT nad typowym BMS w Dubaju rośnie z 11,7 do 17,3 p.p.

![Literatura](Projekt/figures/e17_aging_literature.png)

**Pakiet z modułów potwierdza model skupiony.** Ciecz płynie kolejno przez 4 moduły i nagrzewa się po drodze. Przy szybkim ładowaniu w 35°C i przepływie 20 l/min moduły różnią się o 2,6 K. Zmiana kierunku przepływu co 120 s zmniejsza tę różnicę do 0,8 K. Gradient obniża SOH pakietu po 10 latach o 0,1 do 0,2 p.p., a rewersja przepływu usuwa tę stratę.

![Pakiet z modułów](Projekt/figures/e18_module_uniformity.png)

**Metoda wieloskalowa sprawdzona symulacją każdego dnia.** Symulacja 10 lat liczy w miesiącu dwie doby reprezentatywne. Ten sam układ policzony dzień po dniu, 3650 dób, daje SOH różne o najwyżej 0,09 p.p. we wszystkich klimatach.

**Klimat sprawdzony na normach 1991–2020.** Sinusoidę roczną i dobową porównano z normami IMGW-PIB (Opole), AEMET (Madryt) i NOAA (Dubaj). Średnie miesięczne różnią się o 1,1 do 1,3 K (RMSE). Symulacja 10 lat z temperaturą z norm zmienia SOH o najwyżej 0,46 p.p., a LIFE-PRO nadal spełnia wymaganie 80% we wszystkich klimatach.

![Klimat z norm](Projekt/figures/e20_climate_normals.png)

**Czas ładowania jak w samochodach seryjnych.** Przy 25°C model ładuje się od 10 do 80% w 24,5 min ze średnią mocą 111 kW. Według EV Database MG4 64 kWh potrzebuje 25 min, Tesla Model 3 RWD 24 min, a CUPRA Born 58 kWh 34 min.

![Samochody seryjne](Projekt/figures/e21_charging_benchmark.png)

**Simulink ze standardowych bloków.** Drugi model Simulinka nie zawiera bloków MATLAB Function. Jazda do ładowarki z podgrzewaniem, pakiet, regulator prądu, regulator GS-PI z anti-windupem, obserwator, starzenie w sesji i monitor wymagań są zbudowane z bloków Integrator, Gain, Sum, Product, MinMax, Saturation, Switch, Memory i Lookup Table. Bloki Display pokazują wyniki sesji bezpośrednio na schemacie. Model liczy w czasie ciągłym, a skrypt niejawną metodą Eulera. W 8 sesjach czas ładowania obu implementacji różni się najwyżej o 0,03 min, temperatura rdzenia o 0,01 K, a utrata pojemności o 0,1 ppm.

![Simulink z bloków](Projekt/figures/e22_simulink_bloki.png)

![Pakiet z bloków](Projekt/figures/e22_simulink_pakiet.png)

![Zgodność bloków i skryptu](Projekt/figures/e22_simulink_zgodnosc.png)

**Nastawy szybkiego ładowania na froncie Pareto.** 144 kombinacje limitu prądu, marginesu potencjału anody, Tref ładowania i podgrzewania sprawdzono przy 0, 25 i 35°C. Nastawy LIFE leżą 16 do 30 ppm na sesję nad frontem. Najlepsze są Tref ładowania 25°C i podgrzewanie tylko do 15°C. Te nastawy w LIFE-PRO dają po 10 latach od 0,2 do 0,6 p.p. SOH więcej i mniej energii na chłodzenie. Bez marginesu potencjału anody 12 nastaw przy 0°C powoduje litowanie.

![Front Pareto](Projekt/figures/e23_charging_pareto.png)

**Regulator optymalny, odporny i adaptacyjny w tej samej próbie.** Siedem regulatorów chłodzenia dostaje te same skoki strat, zmianę temperatury zadanej i awarię 40% chłodzenia. Po skoku strat z 1 do 3 kW uchyb sięga 3,9 K z PI, 1,3 K z GS i sprzężeniem w przód, 0,6 K z LQI, H∞ i MRAC oraz 0,2 K z regulatorem ślizgowym. MRAC sam wyznacza sprawność chłodzenia po awarii: 60%, zgodnie z prawdą. Ceną dokładności jest częsta zmiana sterowania, a w H∞ także zapas opóźnienia tylko 12 s w najgorszym przypadku. Równania Riccatiego rozwiązują własne funkcje, bez toolboxów.

![Porównanie regulatorów](Projekt/figures/e24_regulatory.png)

Te same regulatory działają w modelu Simulink ze standardowych bloków. Temperatura rdzenia różni się od skryptu najwyżej o 0,009 K.

![Stanowisko regulatorów w Simulinku](Projekt/figures/e24_simulink_bloki.png)

**Pętla SOH przez 10 lat w Simulinku.** Trzeci model z bloczków zawiera starzenie, pomiar pojemności, estymator RLS i regulator PI poziomu ochrony. SOH różni się od skryptu najwyżej o 0,04 p.p. przez całe 10 lat. Model pokazuje, po co jest sprzężenie od SOH: gdy bateria w Dubaju starzeje się w tempie od 0,7 do 1,3 zakładanego, wynik po 10 latach zmienia się o 18 p.p. w typowym BMS i o 6 p.p. w LIFE-PRO. Granicą jest starzenie szybsze o 10%, przy którym LIFE-PRO osiąga 80,0%.

![Model pętli SOH](Projekt/figures/e25_simulink_bloki.png)

![Zgodność i odporność pętli SOH](Projekt/figures/e25_petla_soh.png)

| Model Simulink | Zawartość | Bloki | MATLAB Function |
|---|---|---:|---:|
| `btms_bloki` | sesja szybkiego ładowania: pakiet, limit prądu, GS-PI, obserwator, starzenie | 372 | 0 |
| `btms_regulatory` | siedem regulatorów chłodzenia w próbie z awarią | 274 | 0 |
| `btms_10_lat` | pętla SOH: starzenie, pomiar, RLS, PI | 232 | 0 |
| `btms_estymator` | filtr Kalmana EKF-AR: SOC, przesunięcie czujnika prądu, rezystancja | 308 | 0 |
| `btms_life_simulink` | pierwsza wersja, te same funkcje co w skryptach | 76 | 6 |

**BMS sam ocenia SOC, czujnik prądu i rezystancję.** Filtr Kalmana z adaptacją wariancji pomiaru i wagą Hubera startuje z błędem do 20 p.p., a czujnik prądu ma przesunięcie do 2 A. Po 10 min błąd średniokwadratowy SOC wynosi średnio 0,34 p.p., w klasycznym filtrze 0,70 p.p., a przy całkowaniu prądu 9,0 p.p. (100 losowych przypadków). Na 166 rozładowaniach ogniwa NASA B0005 filtr myli się średnio o 1,7 p.p., a klasyczny o 3,8 p.p.

![Estymacja SOC](Projekt/figures/e26_estymacja_soc.png)

![Estymacja SOC na pomiarach NASA](Projekt/figures/e26_nasa_soc.png)

Ten sam filtr działa w modelu Simulink ze standardowych bloków. Różnica SOC względem skryptu nie przekracza 10⁻¹² p.p.

![Filtr Kalmana z bloków](Projekt/figures/e26_simulink_filtr.png)

**Limit prądu odporny na nieznaną rezystancję.** Gdy rezystancja baterii jest większa o 30%, niż zakłada model, limit nominalny przepuszcza za duży prąd. W 200 losowych sesjach powoduje litowanie w 28,5% przypadków. Zapas na najgorszy przypadek (LIFE-ROB) i limit z rezystancji estymowanej filtrem Kalmana (LIFE-ADR) usuwają litowanie całkowicie. Adaptacja kosztuje średnio 0,6 min ładowania, a zapas na najgorszy przypadek 1,6 min.

![Limit anody](Projekt/figures/e28_limit_anody.png)

![Pętla szybkiego ładowania](Projekt/figures/schemat_sesji.png)

**Proste reguły dorównują sterowaniu predykcyjnemu.** Nieliniowy regulator MPC przewiduje 15 min ładowania i co 30 s dobiera prąd oraz grzanie. Od −20 do 35°C jego czas ładowania różni się od strategii LIFE najwyżej o 0,3 min. MPC daje za to pokrętło między czasem i energią: przy −10°C oszczędza 0,36 kWh za cenę jednej minuty. Zadania kwadratowe rozwiązuje własna funkcja, bez toolboxów.

![Sterowanie predykcyjne](Projekt/figures/e27_mpc.png)

**Dłuższa trwałość obniża koszt.** W Dubaju bateria osiąga 80% pojemności po 4,1 roku z typowym BMS i po 11,6 roku z LIFE-PRO. Koszt jej zużycia spada z 42 do 17 zł na 100 km przy założonej cenie 600 zł/kWh.

![Trwałość i koszt](Projekt/figures/e13_service_life.png)

## Sprawozdanie

[Sprawozdanie z projektu (PDF)](Sprawozdanie/SPRAWOZDANIE_BTMS.pdf) opisuje w jednym dokumencie cel, model, układ sterowania, wyniki, walidację i wnioski. Wersja do edycji: [DOCX](Sprawozdanie/SPRAWOZDANIE_BTMS.docx).

## Wersja 31.12.2026

- Filtr Kalmana EKF-AR: estymacja SOC, przesunięcia czujnika prądu i rezystancji, sprawdzona w 100 losowych przypadkach i na pomiarach NASA (E26).
- Nieliniowe sterowanie predykcyjne szybkim ładowaniem z własnym solverem programowania kwadratowego (E27).
- Odporny i adaptacyjny limit potencjału anody: strategie LIFE-ROB, LIFE-ADR i MPC-ADR (E28).
- Czwarty model Simulink ze standardowych bloków: `btms_estymator`.
- Zakładka „Estymacja” i nowe strategie w BTMS Studio, laboratorium 7, testy T35 do T40, razem 40.
- Sprawozdanie z projektu w PDF i DOCX.

## Wersja 28.12.2026

- Dwa nowe modele Simulink ze standardowych bloków: `btms_regulatory` (siedem regulatorów chłodzenia) i `btms_10_lat` (pętla SOH z estymatorem RLS i regulatorem PI).
- Regulatory LQI, H∞, SMC i MRAC w jednej próbie z awarią chłodzenia (E24) oraz odporność pętli SOH na błędny model starzenia (E25).
- BTMS Studio uruchamia modele Simulink i porównuje je ze skryptem.
- Polecenie `open_model` otwiera schematy. Gdy Windows blokuje okno Simulinka, pokazuje obraz schematu.
- Laboratorium 6 i testy T29 do T34, razem 34.

## Uruchomienie

MATLAB R2026b bez dodatkowych toolboxów. Simulink tylko do modelu blokowego.

W Windows wystarczy dwukrotnie kliknąć `Projekt/URUCHOM.bat`. Otwiera MATLAB i przewodnik po projekcie. Polecenia w oknie Command Window MATLAB-a:

```matlab
cd Projekt
bms_setup      % ścieżki projektu, raz po starcie MATLAB-a
przewodnik     % cały projekt krok po kroku, z wyjaśnieniami, około 12 min
start_here     % menu pojedynczych eksperymentów
panel          % BTMS Studio, interaktywna aplikacja (dodatek)
run_all        % testy i wszystkie eksperymenty, około 2 h
open_model btms_bloki                           % model Simulink ze standardowych bloków
open_model btms_regulatory                      % porównanie regulatorów, standardowe bloki
open_model btms_10_lat                          % pętla SOH przez 10 lat, standardowe bloki
open_model btms_estymator                       % filtr Kalmana EKF-AR, standardowe bloki
open_model btms_life_simulink                   % model Simulink z blokami MATLAB Function
```

**BTMS Studio** (`panel`) to dodatkowa aplikacja z dziesięcioma zakładkami: przegląd wymagań i testy, szybkie ładowanie z cyfrowym bliźniakiem pakietu i odtwarzaniem sesji, doba użytkowania, 10 lat z pętlą SOH, projekt regulatora GS z suwakiem punktu pracy, porównanie metod sterowania, estymacja SOC przy błędach czujników, mapa bezpiecznego prądu anody, uruchamianie modeli Simulink z porównaniem ze skryptem i galeria wszystkich wykresów.

![BTMS Studio](Projekt/figures/panel.png)

![Zakładka Estymacja](Projekt/figures/panel_estymacja.png)

![Zakładka Simulink](Projekt/figures/panel_simulink.png)

## Eksperymenty

| | Temat | | Temat |
|---|---|---|---|
| E01 | charakterystyki modelu, mapy litowania i starzenia | E12 | wkład kolejnych mechanizmów |
| E02 | szybkie ładowanie, 6 strategii w 6 temperaturach | E13 | czas do 80% SOH i koszt |
| E03 | PI i gain scheduling, analiza częstotliwościowa | E14 | wrażliwość na parametry i użytkowanie |
| E04 | optymalna temperatura ładowania | E15 | awaria chłodzenia, sterowanie odporne i adaptacyjne |
| E05 | 10 lat eksploatacji w 3 klimatach | E16 | pomiar pojemności w BMS i błąd czujnika prądu |
| E06 | Monte Carlo, odporność na niepewność | E17 | model starzenia na tle literatury i danych flotowych |
| E07 | identyfikacja parametrów metodą RLS | E18 | pakiet z 4 modułów, przepływ cieczy i jego rewersja |
| E08 | kształt degradacji na danych NASA B0005 | E19 | weryfikacja metody wieloskalowej, symulacja każdego dnia |
| E09 | model Simulink i porównanie ze skryptem | E20 | model klimatu na tle norm 1991–2020 |
| E10 | stabilność odporna, wspólna funkcja Lapunowa | E21 | szybkie ładowanie na tle samochodów seryjnych |
| E11 | ochrona baterii na postoju | E22 | model Simulink ze standardowych bloków |
| E24 | regulatory LQI, H∞, SMC i MRAC na tle PI i GS | E23 | front Pareto parametrów szybkiego ładowania |
| E25 | pętla SOH przez 10 lat w Simulinku ze standardowych bloków | E26 | estymacja SOC filtrem Kalmana, symulacja i dane NASA |
| E27 | sterowanie predykcyjne szybkim ładowaniem | E28 | odporny i adaptacyjny limit potencjału anody |

Wszystkie liczby: [PODSUMOWANIE.md](Projekt/results/PODSUMOWANIE.md). Równania i metodyka: [DOKUMENTACJA.md](Projekt/docs/DOKUMENTACJA.md). Sprawozdanie: [PDF](Sprawozdanie/SPRAWOZDANIE_BTMS.pdf). Ćwiczenia: [LABORATORIUM.md](LABORATORIUM.md). Wykład: [PDF](Prezentacja/BTMS_WYKLAD_FABIANEK_FORTUNA.pdf), [PPTX](Prezentacja/BTMS_WYKLAD_FABIANEK_FORTUNA.pptx).

## Zakres ważności

Współczynniki starzenia pochodzą z literatury, a nie z pomiarów tego pakietu. Eksperyment E17 pokazuje, jak wyniki zmieniają się przy starzeniu szybszym, jak w źródle. Wyniki służą do porównania strategii. Bezwzględne wartości SOH wymagają kalibracji na rzeczywistym ogniwie.
