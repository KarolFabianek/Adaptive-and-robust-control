# Sterowanie ładowaniem i temperaturą baterii pojazdu elektrycznego z ograniczeniem starzenia

**Karol Fabianek, Paweł Fortuna.** Sterowanie adaptacyjne i odporne, Politechnika Opolska, WEAiI.

Czy bateria samochodu elektrycznego może po 10 latach zachować co najmniej 80% pojemności, także w upale i przy szybkim ładowaniu? Projekt odpowiada modelem pakietu 96s50p (60,5 kWh), trzema pętlami sterowania i symulacją 10 lat eksploatacji.

![Dziesięć lat w Dubaju](Projekt/figures/animacja_10_lat.gif)

## Wyniki

![Przegląd wyników](Projekt/figures/przeglad_wynikow.png)

| SOH po 10 latach | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---|---:|---:|---:|---:|---:|
| Opole, średnio 8,5°C | 81,1% | 85,0% | 87,9% | 87,6% | 87,6% |
| Madryt, średnio 15°C | 79,1% | 82,3% | 85,2% | 84,6% | 84,6% |
| Dubaj, średnio 28°C | 69,2% | 72,5% | 78,3% | 80,8% | **81,3%** |

| Strategia | Zasada działania |
|---|---|
| STD-100, STD-90 | typowy BMS, ładowanie w domu od razu do 100 albo 90% |
| LIFE | ładowanie do 79% kończone przed wyjazdem, limit prądu z potencjału anody, podgrzewanie przed szybkim ładowaniem |
| LIFE-ADAPT | LIFE z pętlą, która co miesiąc porównuje zmierzony SOH z planem i zmienia poziom ochrony |
| LIFE-PRO | LIFE-ADAPT z chłodzeniem na postoju z energii baterii |

## Sterowanie w trzech skalach czasu

```mermaid
flowchart LR
  M["Miesiąc<br/>RLS i PI od SOH"] -->|"poziom ochrony λ"| D["Sesja i doba<br/>docelowy SOC, prąd, podgrzewanie"]
  D -->|"wartości zadane"| S["1 sekunda<br/>GS-PI, obserwator, limity prądu"]
  S -->|"prąd, chłodzenie"| B["Pakiet 96s50p<br/>1RC, ciepło, anoda, starzenie"]
  B -->|"temperatura, napięcie"| S
  B -->|"pojemność"| M
```

## Co wynika z projektu

**Najtańsza ochrona to niższy SOC.** Samo obniżenie celu ładowania ze 100 do 79% daje od 4,6 do 5,9 p.p. SOH. Pętla adaptacyjna dokłada 2,5 p.p. tam, gdzie jest potrzebna, czyli w Dubaju. W Opolu i Madrycie oddaje nadwyżkę trwałości jako większy zasięg.

![Wkład mechanizmów](Projekt/figures/e12_ablation.png)

**Anoda pracuje około 100 mV nad potencjałem litu.** Przy 0°C bezpieczny prąd wynosi 0,29C, przy 25°C już 1,85C. Podgrzanie pakietu w drodze skraca ładowanie przy 0°C z 47 do 21 minut i eliminuje litowanie.

![Prąd ładowania bez litowania](Projekt/figures/e01_plating_map.png)

**Bateria przegrzewa się na parkingu, nie przy ładowarce.** W Dubaju rdzeń przekraczał 40°C w 30 ze 120 miesięcy, zawsze po postoju bez ładowarki. Chłodzenie z baterii zużywa około 1 p.p. SOC dziennie i utrzymuje rdzeń do 33°C.

![Ochrona na postoju](Projekt/figures/e11_parking_protection.png)

**Pętla chłodzenia jest stabilna przy dowolnie szybkich zmianach punktu pracy.** Wspólna funkcja Lapunowa istnieje dla 952 wariantów układu: ρ od 4 do 20 K i parametry cieplne zmienione o ±20%. Zapas opóźnienia przekracza 6 minut.

![Stabilność odporna](Projekt/figures/e10_robust_stability.png)

**Sterownik sam wykrywa awarię chłodzenia.** Pompa traci 80% sprawności w piątej minucie ładowania. Estymator RLS zauważa to po 60 s z bilansu ciepła, bez dodatkowego czujnika, i dobiera prąd tak, aby rdzeń nie przekroczył 36°C. W 200 losowych awariach najwyższa temperatura wyniosła 36,2°C, z regulatorem ślizgowym 39,5°C, a bez nadzoru 47,6°C. Ceną jest dłuższe ładowanie.

![Awaria chłodzenia](Projekt/figures/e15_fault_tolerance.png)

**Sprzężenie od zmierzonego SOH kompensuje błędy modelu.** Spośród 50 pakietów o losowych parametrach wymaganie spełnia 72% z typowym BMS i 96% z pętlą adaptacyjną.

![Monte Carlo](Projekt/figures/e06_monte_carlo_madryt.png)

**Dłuższa trwałość obniża koszt.** W Dubaju bateria osiąga 80% pojemności po 5,2 roku z typowym BMS i po 11,3 roku z LIFE-PRO. Koszt jej zużycia spada z 33 do 17 zł na 100 km przy założonej cenie 600 zł/kWh.

![Trwałość i koszt](Projekt/figures/e13_service_life.png)

## Uruchomienie

MATLAB R2026b bez dodatkowych toolboxów. Simulink tylko do modelu blokowego.

W Windows wystarczy dwukrotnie kliknąć `Projekt/URUCHOM.bat`. Otwiera MATLAB i przewodnik po projekcie. Polecenia w oknie Command Window MATLAB-a:

```matlab
cd Projekt
przewodnik     % cały projekt krok po kroku, z wyjaśnieniami, około 10 min
start_here     % menu pojedynczych eksperymentów
panel          % interaktywny panel
run_all        % testy i wszystkie eksperymenty, około 45 min
```

![Panel](Projekt/figures/panel.png)

## Eksperymenty

| | Temat | | Temat |
|---|---|---|---|
| E01 | charakterystyki modelu, mapy litowania i starzenia | E08 | kształt degradacji na danych NASA B0005 |
| E02 | szybkie ładowanie, 6 strategii w 6 temperaturach | E09 | model Simulink i porównanie ze skryptem |
| E03 | PI i gain scheduling, analiza częstotliwościowa | E10 | stabilność odporna, wspólna funkcja Lapunowa |
| E04 | optymalna temperatura ładowania | E11 | ochrona baterii na postoju |
| E05 | 10 lat eksploatacji w 3 klimatach | E12 | wkład kolejnych mechanizmów |
| E06 | Monte Carlo, odporność na niepewność | E13 | czas do 80% SOH i koszt |
| E07 | identyfikacja parametrów metodą RLS | E14 | wrażliwość na parametry i użytkowanie |
| | | E15 | awaria chłodzenia, sterowanie odporne i adaptacyjne |

Wszystkie liczby: [PODSUMOWANIE.md](Projekt/results/PODSUMOWANIE.md). Równania i metodyka: [DOKUMENTACJA.md](Projekt/docs/DOKUMENTACJA.md). Ćwiczenia: [LABORATORIUM.md](LABORATORIUM.md). Wykład: [PDF](Prezentacja/BTMS_WYKLAD_FABIANEK_FORTUNA.pdf), [PPTX](Prezentacja/BTMS_WYKLAD_FABIANEK_FORTUNA.pptx).

## Zakres ważności

Współczynniki starzenia pochodzą z literatury, a nie z pomiarów tego pakietu. Wyniki służą do porównania strategii. Bezwzględne wartości SOH wymagają kalibracji na rzeczywistym ogniwie.
