# Dokumentacja techniczna projektu

**Sterowanie ładowaniem i temperaturą baterii pojazdu elektrycznego z ograniczeniem starzenia**

Cel: co najmniej 80% pojemności baterii po 10 latach eksploatacji.

Karol Fabianek, Paweł Fortuna, Sterowanie adaptacyjne i odporne, Politechnika Opolska, WEAiI

Wszystkie liczby w tym dokumencie pochodzą z plików `Projekt/results/*.csv`, wygenerowanych w MATLAB R2026b z Simulinkiem. Odtworzysz je poleceniem `run_all`. Zwięzły opis całości zawiera [sprawozdanie](../../Sprawozdanie/SPRAWOZDANIE_BTMS.pdf). Ćwiczenia laboratoryjne opisuje [LABORATORIUM.md](../../LABORATORIUM.md), a tekst wykładu plik [SKRYPT_WYKLADU.md](../../Prezentacja/SKRYPT_WYKLADU.md).

---

## Spis treści

1. [Cel i założenia](#1-cel-i-założenia)
2. [Model obiektu](#2-model-obiektu)
3. [Model starzenia](#3-model-starzenia)
4. [Układ sterowania](#4-układ-sterowania)
5. [Metodyka symulacji](#5-metodyka-symulacji)
6. [Wyniki](#6-wyniki)
7. [Odporność i walidacja](#7-odporność-i-walidacja)
8. [Spełnienie wymagań](#8-spełnienie-wymagań)
9. [Ograniczenia](#9-ograniczenia)
10. [Struktura kodu](#10-struktura-kodu)
11. [Bibliografia](#11-bibliografia)

---

## 1. Cel i założenia

| # | Założenie | Jak je mierzymy |
|---|---|---|
| 1 | Żywotność: **SOH ≥ 80% po 10 latach** | symulacja 120 miesięcy, SOH = pojemność / pojemność początkowa |
| 2 | Utrzymanie pojemności | rozkład strat na starzenie kalendarzowe, cykliczne i litowanie |
| 3 | Sterowanie parametrami ładowania | prąd DC i AC, napięcie CV, okno SOC, moment ładowania, temperatura ładowania |
| 4 | Nominalne parametry temperaturowe | Tc < 40°C w pracy, ładowanie DC w oknie około 20 do 35°C, brak litowania anody |

Obiekt jest ten sam co na wykładzie: pakiet **96s50p** z 4800 ogniw 18650 NMC/grafit. Jedno ogniwo ma 3,6 V, 3,5 Ah i 28 mΩ. Daje to 345,6 V, 175 Ah, 60,48 kWh i 53,76 mΩ.

Projekt rozszerza pierwotny model z wykładu (tag `v1-wyklad`) i usuwa jego uproszczenia:

| Ograniczenie z wykładu | Rozwiązanie w projekcie |
|---|---|
| brak OCV(SOC) i obwodów RC | model ECM 1RC + tablica OCV NMC/grafit |
| brak kontroli napięcia | pełne CC-CV, 4,20 V/ogniwo, koniec przy C/20 |
| rezystancja z funkcji liniowej | R(T) wg Arrheniusa, identyfikacja RLS online (E07) |
| Tc niemierzalne | obserwator zredukowanego rzędu |
| SOC przyjęte jako znane | filtr Kalmana EKF-AR z estymacją błędu czujnika i rezystancji (E26) |
| brak sprzężenia wpływu SOH na R i Qn | co miesiąc SOH skaluje pojemność i rezystancje |
| przyjęte współczynniki starzenia | model półempiryczny + Monte Carlo + dane NASA B0005 |

---

## 2. Model obiektu

Rysunek pokazuje oba modele: obwód zastępczy ogniwa i dwuwęzłową sieć cieplną pakietu. Parametry na rysunku pochodzą z `bms_params.m`.

![Model obiektu](../figures/schemat_modelu.png)

### 2.1 Model elektryczny. ECM 1RC

Prąd ładowania jest dodatni. Dla ogniwa:

$$U = \mathrm{OCV}(SOC) + U_1 + R_0(T, SOC, SOH)\, I$$

$$U_1[k+1] = a\,U_1[k] + R_1 (1 - a)\, I[k], \qquad a = e^{-\Delta t/\tau_1}$$

Dyskretyzacja gałęzi RC jest dokładna (dla stałego prądu w kroku). R0 + R1 = 28 mΩ przy 25°C, czyli tyle, ile rezystancja z wykładu. τ1 = 40 s.

Zależności rezystancji:

$$R(T, SOC, SOH) = R_{ref}\; e^{\frac{E_a}{R_g}\left(\frac{1}{T} - \frac{1}{T_{ref}}\right)}\; \big(1 + 0{,}2\,(0{,}5 - SOC)\big)\; \big(1 + \gamma_R (1 - SOH)\big)$$

E_a = 22 kJ/mol, γ_R = 2,5 (spadek SOH o 20 p.p. oznacza wzrost rezystancji o 50%).

### 2.2 Potencjał anody i litowanie (Li plating)

Potencjał równowagowy grafitu U_an(x) opisuje aproksymacja Doyle'a i in. (1996). Stopień zlitowania wynosi x = 0,03 + 0,77·SOC. Pod obciążeniem:

$$\varphi_{an} = U_{an}(SOC) - I\, R_{an}(T, SOH), \qquad R_{an} = 14\ \mathrm{m\Omega}\cdot e^{\frac{50\,000}{R_g}\left(\frac{1}{T}-\frac{1}{T_{ref}}\right)}$$

Gdy φ_an < 0 V względem Li/Li⁺, część prądu f_pl = min(0,1; 1 V⁻¹·(−φ_an)) osadza metaliczny lit. Z tego 20% (η_irr) traci się trwale.

> **Ciekawostka.** Przy SOC 80% anoda pracuje tylko około 100 mV nad potencjałem litu. Przy 25°C bezpieczny prąd wynosi około 1,85C, przy 0°C już tylko 0,29C (`results/e01_plating_map.csv`). Dlatego nawet wolne ładowanie AC (0,18C) zimą do 100% może litować anodę.

### 2.3 Model cieplny. Dwa węzły (jak na wykładzie)

Model rdzeń i powierzchnia ma tę samą strukturę co model ogniwa cylindrycznego Forgeza i in. (2010), tu w skali całego pakietu.

$$C_c \frac{dT_c}{dt} = \underbrace{I^2 R_0 + U_1^2/R_1}_{\dot Q_{gen}} - G_{cs}(T_c - T_s)$$

$$C_s \frac{dT_s}{dt} = G_{cs}(T_c - T_s) - G_{amb}(T_s - T_a) - \dot Q_{act}$$

C_c = 157,6 kJ/K, C_s = 49,8 kJ/K, G_cs = 1650 W/K, G_amb = 25 W/K.

Element wykonawczy u ∈ [−1, 1]:

- chłodzenie (u > 0): Q̇ = min(6,5 kW·u; G_cool·u·(T_s − 18°C)), G_cool = 470 W/K, chiller COP = 2,6,
- grzanie (u < 0): grzałka PTC 5 kW w obiegu cieczy (sprawność 0,95).

Równania cieplne całkujemy **niejawną metodą Eulera**: w każdym kroku rozwiązujemy układ 2×2. Metoda jest bezwarunkowo stabilna, więc postój symulujemy z krokiem 60 s. Dzięki temu symulacja 10 lat eksploatacji trwa kilka sekund. Bilans energii jest spełniony z dokładnością 10⁻⁹ J na krok (test T1).

W jeździe moc układu termicznego (pompa, chiller, grzałka) pobiera bateria razem z mocą napędu. Przy ładowaniu pokrywa ją ładowarka. Chłodzenie postojowe w LIFE-PRO zasila bateria.

### 2.4 Pakiet z modułów chłodzonych szeregowo (E18)

Model z punktu 2.3 opisuje średnią temperaturę pakietu. W pakiecie ciecz płynie kolejno przez moduły i nagrzewa się po drodze, więc moduł przy wylocie jest cieplejszy od modułu przy wlocie. W E18 pakiet ma 4 moduły (`P.n_mod = 4`). Ciecz o pojemności cieplnej strumienia G_fluid = 1200 W/K (około 20 l/min glikolu 50%) nagrzewa się o Q̇_act/G_fluid. Moduł k ma w stanie ustalonym odchyłkę od średniej

$$\Delta T_k = \left(\frac{k - 1/2}{n} - \frac{1}{2}\right)\frac{\dot Q_{act}}{G_{fluid}}$$

Średnia odchyłek wynosi zero, więc bilans energii pakietu się nie zmienia (test T21). Odchyłki dążą do stanu ustalonego ze stałą czasową (C_c + C_s)/(G_cool·|u| + G_amb), czyli około 7 min przy pełnym przepływie i 2,3 h bez przepływu. Potencjał anody, litowanie i starzenie liczymy osobno dla każdego modułu w jego temperaturze. Moduły są połączone szeregowo, więc pojemność pakietu wyznacza najsłabszy moduł. Bez gradientu i rozrzutu model modułowy daje wynik modelu skupionego (test T22). Okresowa zmiana kierunku przepływu (`P.flow_rev_s`) zamienia rolami moduły przy wlocie i wylocie. Ten sposób chłodzenia opisali Mahamud i Park (2011) dla przepływu powietrza.

---

## 3. Model starzenia

Utrata pojemności jest sumą trzech składowych (addytywność to założenie, typowe w literaturze):

$$1 - SOH = Q_{cal} + Q_{cyc} + Q_{pl}$$

| Składowa | Postać | Czynniki stresu |
|---|---|---|
| kalendarzowa | $Q_{cal} = k_{cal}\, t_{eq}^{0{,}75}$ (Schmalstieg i in. 2014) | Arrhenius E_a = 58 kJ/mol, napięcie: $f_V \propto 7{,}543\,\mathrm{OCV}(SOC) - 23{,}75$ |
| cykliczna | $Q_{cyc} = k_{cyc}\, FEC_{eq}^{0{,}5}$ | Arrhenius E_a = 30 kJ/mol (31,7 kJ/mol u Wanga i in. 2011), C-rate: $e^{0{,}35(C-1)}$, SOC > 80% |
| litowanie | $Q_{pl} = \eta_{irr}\int f_{pl}\, I\, dt / Q$ | potencjał anody (rozdz. 2.2) |

**Metoda czasu zastępczego.** W źródłach czynnik stresu f mnoży utratę pojemności: Q = f·k·t^z. Przy Q = k·t_eq^z czas zastępczy rośnie więc w każdym kroku o $f^{1/z}\Delta t$:

$$t_{eq} = \sum (f_T f_V)^{1/z_{cal}}\, \Delta t, \qquad FEC_{eq} = \sum (f_T f_C f_S)^{1/z_{cyc}}\, \Delta FEC$$

Przy stałych warunkach daje to dokładnie postać źródłową. Przy zmiennych warunkach model poprawnie sumuje okresy o różnej temperaturze i SOC (lato i zima, postój i jazda) i nie „resetuje” krzywej t^0,75. Poprzednia wersja projektu dodawała $f\,\Delta t$ bez wykładnika 1/z. Efektywna energia aktywacji spadała wtedy z 55 do 41 kJ/mol, a model zaniżał starzenie w upale (E17).

**Kalibracja** (test T10): 9% utraty kalendarzowej po 10 latach w 25°C przy SOC 50% oraz 12% utraty cyklicznej po 1000 FEC w 25°C przy 1C. Nie są to pomiary konkretnego ogniwa, dlatego w rozdziale 7 badamy wpływ ich niepewności.

**Porównanie z literaturą** (E17, test T19). Starzenie kalendarzowe ma w całym zakresie temperatury i SOC kształt modelu Schmalstiega i in. (2014), wyznaczonego dla ogniwa Sanyo UR18650E. Poziom wynosi 0,62 wartości źródłowej: 9% zamiast 14,4% po 10 latach w 25°C przy SOC 50%. Nowsze ogniwa NMC starzeją się wolniej, a rozrzut wyników między badaniami jest duży. Model elektrochemiczny Su i in. (2021), sprawdzony na ogniwie Sanyo 18650, daje 6,4% po 10 miesiącach w 25°C przy SOC 100%. Model projektu daje w tych warunkach 2,5%, a model Schmalstiega 3,9%. Typowy BMS w modelu traci od 1,3 do 1,6% pojemności rocznie w Opolu i od 1,7 do 2,0% w Madrycie. Dane flotowe Geotab podają średnio 1,8% rocznie dla ponad 10 000 pojazdów (2024) i 2,3% rocznie dla 22 700 pojazdów (aktualizacja ze stycznia 2026). Pojazdy rzadko ładowane szybko tracą 1,5% rocznie, a w gorącym klimacie o około 0,4% rocznie więcej. W klimacie umiarkowanym model leży więc w dolnej części zakresu danych flotowych. W Dubaju typowy BMS traci w modelu od 3,1 do 3,6% rocznie, czyli wyraźnie więcej, niż sugerują dane flotowe dla gorącego klimatu. Model jest bardziej wrażliwy na temperaturę niż średnia flotowa, bo energia aktywacji pochodzi z badań ogniw przechowywanych w stałej temperaturze, a średnia 28°C w Dubaju przekracza typowe klimaty gorące we flocie. Geotab zauważa też, że ładowanie do 100% tuż przed jazdą ma mały wpływ na trwałość. Model daje ten sam wniosek: szkodzi postój przy wysokim SOC, a nie samo ładowanie (E12, ładowanie kończone przed wyjazdem). Wariant pesymistyczny, ze starzeniem kalendarzowym jak w źródle, liczy E17. Keil i in. (2016) pokazali, że utrata kalendarzowa rośnie z SOC schodkowo, zgodnie z fazami grafitu. Model projektu, tak jak model Schmalstiega, opisuje ten wpływ gładką funkcją napięcia.

> **Ciekawostka: kształt V** (Waldmann i in. 2014). Zużycie na jedno ładowanie ma minimum w funkcji temperatury. Lewe ramię tworzy litowanie (zimno), prawe wzrost SEI (ciepło). Minimum przesuwa się z prądem: przy 0,5C leży w **5°C**, przy 1C w **14°C**, a przy 1,71C w **22°C** (`results/e01_v_shape.csv`). Im szybciej ładujemy, tym cieplejsza powinna być bateria.

---

## 4. Układ sterowania

Sterowanie ma trzy warstwy o różnych skalach czasu. Wolna pętla raz w miesiącu mierzy SOH i ustala poziom ochrony λ. Warstwa sesji i doby zamienia λ na docelowy SOC, podgrzewanie i progi chłodzenia. Szybka pętla co 1 s liczy prąd ładowania i sterowanie chłodzeniem.

![Struktura układu sterowania](../figures/schemat_ukladu.png)

### 4.1 Regulator temperatury. PI z gain schedulingiem (z wykładu)

$$e = \hat T_c - T_{ref}, \qquad u = \mathrm{sat}_{[0,1]}\big(K_p(\rho)\, e + z + u_{FF}\big), \qquad u_{FF} = 0{,}7\,\frac{\hat{\dot Q}_{gen}}{6500\ \mathrm W}$$

$$\rho = T_s - T_{chill}, \qquad k(\rho) = \mathrm{clip}(17/\rho;\ 1;\ 3), \qquad K_p = 0{,}0725\,k,\quad K_i = 47{,}5\cdot 10^{-6}\,k$$

Anti-windup działa przez całkowanie warunkowe: integrator zatrzymuje się, gdy dalsze całkowanie pogłębiałoby nasycenie. Uzasadnienie harmonogramu: wzmocnienie obiektu ∂Q̇/∂u = G_cool·ρ maleje, gdy powierzchnia stygnie. Harmonogram utrzymuje stały iloczyn K_p·G_cool·ρ, czyli stałe wzmocnienie pętli otwartej (E03).

Dodatkowo działa grzanie typu P: u = −min(1; 0,25·(T_pre − T̂_c)). Włącza się w strategii LIFE przed szybkim ładowaniem i w jego trakcie, gdy T̂_c < 22°C.

### 4.2 Obserwator temperatury rdzenia

$$C_c \frac{d\hat T_c}{dt} = \hat{\dot Q}_{gen} - G_{cs}(\hat T_c - T_s^{pom})$$

Błąd estymacji zanika ze stałą czasową C_c/G_cs ≈ 95 s, niezależnie od sterowania (test T8: błąd < 0,1 K po 10 min przy błędzie początkowym 5 K).

### 4.3 Warstwowy regulator prądu ładowania

$$I = \min\big(I_{baza},\ I_{profil}(SOC),\ I_{term}(T_c),\ I_{tab}(T_c),\ I_{an},\ I_{CV}\big)$$

| Limit | Strategie | Opis |
|---|---|---|
| I_baza | wszystkie | DC: 300 A (lub mniej z λ), AC: 11 kW / U |
| I_profil | STD, wykład | redukcja od 70% SOC do 130 A przy 80% |
| I_term | SAFE, STD, LIFE | nadzór od 36,5 do 39,5°C: od 300 do 110 A |
| I_tab | STD | statyczna tablica C_max(T) typowego BMS |
| **I_an** | **LIFE** | $I_{an} = n_p\,(U_{an}(SOC) - 15\ \mathrm{mV}) / R_{an}(\hat T_c, \widehat{SOH})$, największy prąd bez litowania |
| I_CV | wszystkie | $U \le 4{,}20$ V na ogniwo, koniec przy I < C/20 |

Limit I_an wynika z modelu, a nie z tablicy. Sam maleje przy niskiej temperaturze, wysokim SOC i starzeniu (R_an rośnie), więc jest adaptacyjny.

### 4.4 Polityka ładowania i nadrzędna pętla SOH

Jedno „pokrętło” λ ∈ [0, 1] (0 = komfort, 1 = maksymalna ochrona) ustawia cztery parametry:

| Parametr | λ = 0 | λ = 1 |
|---|---|---|
| docelowy SOC ładowania AC | 85% | 65% |
| limit prądu DC (bez zmian do λ = 0,3) | 300 A | 165 A |
| próg chłodzenia na postoju z wtyczką | 32°C | 22°C |
| temperatura zadana chłodzenia w jeździe | 32°C | 22°C |

**Estymator RLS z zapominaniem** (λ_f = 0,85, raz w miesiącu) dopasowuje lokalny model SOH(t) = θ₁ + θ₂t do zaszumionych pomiarów pojemności (σ = 0,5 p.p.). Daje poziom i trend SOH.

**Regulator PI budżetu zdrowia:**

$$e = SOH_{ref}(t) - \widehat{SOH}, \qquad \lambda = \mathrm{sat}_{[0,1]}\Big(\lambda_0 + 8\,e + 1{,}5 \sum e\Big)$$

$$SOH_{ref}(t) = 1 - 0{,}18\,(t/10)^{0{,}65}$$

Trajektoria odniesienia kończy się na 82%, czyli z zapasem 2 p.p. nad celem. Wykładnik 0,65 odpowiada naturalnemu kształtowi starzenia (między √t a t^0,75).

### 4.5 Porównywane strategie

| Strategia | Chłodzenie | Prąd | AC | Postój | Adaptacja |
|---|---|---|---|---|---|
| CC (wykład) | stałe u = 0,2 | profil SOC | brak | brak | brak |
| PI / GS (wykład) | PI / GS-PI | profil SOC | brak | brak | brak |
| GS-SAFE (wykład) | GS-PI + FF | profil + nadzór term. | brak | brak | brak |
| **STD-100 / STD-90** | PI, T_ref = 30°C | profil + nadzór + tablica BMS | od razu do 100 / 90% | brak | brak |
| **LIFE** | GS-PI + FF + grzanie | I_an + nadzór + CV | „just in time” do 79% | chłodzenie > 29°C | brak |
| **LIFE-ADAPT** | jak LIFE | jak LIFE | jak LIFE, cel z λ | jak LIFE, próg z λ | **RLS i PI ustawiają λ** |
| **LIFE-PRO** | jak LIFE | jak LIFE | jak LIFE-ADAPT | także bez ładowarki: chłodzenie powyżej 33°C z energii baterii, do 31°C | jak LIFE-ADAPT |
| **LIFE-ROB** | jak LIFE | I_an dla rezystancji anody większej o 43% | jak LIFE | jak LIFE | brak, zapas na najgorszy przypadek |
| **LIFE-ADR** | jak LIFE | I_an z rezystancji z filtru EKF-AR | jak LIFE | jak LIFE | **estymata rezystancji w limicie prądu** |
| **MPC** | z predykcji na 15 min | z predykcji, ograniczony przez I_an | jak LIFE | jak LIFE | brak |
| **MPC-ADR** | jak MPC | jak MPC, I_an jak w LIFE-ADR | jak LIFE | jak LIFE | jak LIFE-ADR |

Strategie LIFE-ROB, LIFE-ADR, MPC i MPC-ADR zmieniają tylko szybkie ładowanie. Opisują je punkty 4.7 i 4.8, a wyniki E27 i E28.

### 4.6 Estymator SOC. Filtr Kalmana adaptacyjny i odporny (EKF-AR)

BMS nie mierzy SOC. Całkowanie prądu przenosi błąd początkowy i błąd czujnika prądu na wynik, a filtr Kalmana koryguje je pomiarem napięcia (Plett 2015, tom II). Funkcja `soc_ekf` estymuje cztery stany jednego ogniwa: SOC, napięcie gałęzi RC, przesunięcie czujnika prądu b i mnożnik rezystancji r. Zhao, Duncan i Howey (2017) pokazali, że przesunięcie czujnika prądu jest obserwowalne razem z SOC, gdy nachylenie OCV jest niezerowe.

$$x = [SOC,\ V_1,\ b,\ r]^T, \qquad I = I_{m} - b$$

$$U = \mathrm{OCV}(SOC) + V_1 + r\,R_0(T, SOC)\,I$$

$$SOC^+ = SOC + \frac{\Delta t\, I}{3600\,Q\,SOH}, \qquad V_1^+ = a V_1 + r R_1 (1 - a) I, \qquad b^+ = b, \qquad r^+ = r$$

Korekta w każdej sekundzie:

$$\nu = U_m - \hat U, \qquad S = H C H^T + R, \qquad K = C H^T / S, \qquad \hat x \leftarrow \hat x + K \nu$$

$$H = \left[\ \frac{d\,\mathrm{OCV}}{d\,SOC},\ \ 1,\ \ -r R_0,\ \ R_0 I\ \right]$$

Macierz kowariancji C aktualizuje postać Josepha, która zachowuje symetrię i dodatnią określoność mimo zaokrągleń.

**Adaptacja.** Wariancja pomiaru R wynika z filtrowanej mocy innowacji (Mehra 1970, Mohamed i Schwarz 1999). Stała czasowa filtru wynosi 60 s:

$$\hat C_\nu \leftarrow \hat C_\nu + \frac{\Delta t}{T_\nu}\left(\nu^2 - \hat C_\nu\right), \qquad R = \max\left(R_{nom},\ \hat C_\nu - H C H^T\right)$$

Gdy model przestaje pasować do pomiaru, na przykład na mrozie, R rośnie i filtr mniej ufa napięciu.

**Odporność.** Innowacja większa niż 3 odchylenia dostaje wagę Hubera: R jest mnożone przez w², gdzie w = |ν|/(3√S). Pojedyncza próbka odstająca zmienia więc estymatę tylko w ograniczonym stopniu.

Klasyczny filtr porównawczy EKF ma dwa stany (SOC i V₁) i stałe kowariancje. Nastawy obu filtrów są w sekcji `P.ekf` pliku `bms_params.m`.

### 4.7 Odporny i adaptacyjny limit anody (LIFE-ROB, LIFE-ADR, MPC-ADR)

Limit I_an z punktu 4.3 korzysta z rezystancji anody R_an z modelu. Zapas 15 mV chroni przed litowaniem, dopóki błąd względny rezystancji nie przekracza

$$\delta_{max} = \frac{\varphi_{m}}{U_{an}(SOC) - \varphi_{m}}, \qquad \varphi_m = 15\ \mathrm{mV}$$

Jest to od 10% przy SOC 20% do 17% przy SOC 80%. Rezystancja ogniw po latach i na mrozie może różnić się bardziej. Dwa warianty limitu usuwają tę słabość:

$$I_{an} = n_p\,\frac{U_{an}(SOC) - \varphi_m}{(1 + \delta)\,\bar r\,R_{an}(\hat T_c, \widehat{SOH})}$$

| Wariant | Mnożnik $\bar r$ | Zapas δ | Zasada |
|---|---|---:|---|
| LIFE | 1 | 0 | model nominalny |
| LIFE-ROB | 1 | 43% | najgorszy przypadek: rezystancja +30% i dodatkowo R_an +10% |
| LIFE-ADR | $\hat r + 2\sigma_r$ | 10% | górna granica przedziału ufności estymaty z filtru EKF-AR |

Na początku sesji σ_r jest duże i LIFE-ADR ładuje ostrożnie. W miarę zbierania pomiarów σ_r maleje i limit zbliża się do rzeczywistego. Założenie: rezystancja anody rośnie w tej samej proporcji co rezystancja całego ogniwa, z odchyłką do 10%, którą pokrywa δ.

### 4.8 Sterowanie predykcyjne szybkim ładowaniem (MPC)

![Pętla szybkiego ładowania](../figures/schemat_sesji.png)

Regulator `mpc_charging` co 30 s przewiduje przebieg ładowania na 15 min (30 kroków) nieliniowym modelem `pack_step` i wyznacza jednocześnie prąd oraz chłodzenie albo grzanie. Koszt jest wyrażony w minutach:

$$J = \sum_{k=1}^{N} 2 T_s\, \frac{SOC_{cel} - SOC_k}{SOC_{cel} - SOC_0} - \frac{60\,Q\,SOH}{I_{max}}\, SOC_N + w_E E_{term} + w_Q \Delta Q + w_s \sum_{k=1}^{N} s_k$$

$$0 \le I_k \le I_{max}, \quad -1 \le u_k \le 1, \quad \varphi_{an,k} \ge 15\ \mathrm{mV}, \quad U_k \le 4{,}2\ \mathrm V, \quad T_{c,k} \le 37\ ^\circ\mathrm C, \quad SOC_k \le SOC_{cel}$$

Pierwszy składnik to czas ładowania, drugi wycenia ładunek dostarczony w horyzoncie, trzeci i czwarty to energia układu termicznego (w_E = 0,1 min/kWh) i utrata pojemności (w_Q = 0,01 min/ppm). Zmienne s_k rozluźniają ograniczenia stanu za wysoką karę, dzięki czemu zadanie ma zawsze rozwiązanie.

Model jest linearyzowany wzdłuż poprzedniego rozwiązania. W każdej próbce wykonywana jest jedna iteracja (real-time iteration, Diehl i in. 2005), czyli jedno zadanie kwadratowe z 90 zmiennymi. Rozwiązuje je własna funkcja `qp_ipm`: algorytm punktu wewnętrznego z predyktorem i korektorem Mehrotry (Nocedal i Wright 2006). Projekt nie wymaga więc Optimization Toolbox ani MPC Toolbox. Między próbkami, gdy MPC wybiera prąd na granicy, prąd podąża co sekundę za bieżącym limitem anody.

Wariant MPC-ADR przewiduje z rezystancją z filtru EKF-AR i z limitem anody jak w LIFE-ADR. Łączy więc adaptację, odporność i predykcję.

---

## 5. Metodyka symulacji

### 5.1 Sesja szybkiego ładowania (E02–E04, E09)

Każda sesja zaczyna się od 15 min jazdy autostradą (30 kW) do ładowarki. W tym czasie LIFE podgrzewa albo schładza pakiet. SOC na początku jazdy dobrano tak, aby pakiet bez układu termicznego dojeżdżał do ładowarki z SOC 20%. Energię układu termicznego w jeździe pobiera bateria, więc LIFE przy 0°C dojeżdża z SOC 18%. Potem następuje ładowanie do 80% SOC z krokiem 1 s. Wskaźniki: czas, T_c,max, energia układu termicznego, minimalny potencjał anody, litowanie oraz utrata pojemności na sesję w ppm, liczona przy stanie baterii po około 3 latach.

### 5.2 Symulacja 10 lat (E05, E06). Metoda wieloskalowa

W każdym z 120 miesięcy symulujemy dwa reprezentatywne dni:

- **dzień roboczy:** dom z wallboxem 11 kW (00 do 07), jazda 30 min, praca bez wtyczki (07:30 do 17), jazda 30 min, dom (17:30 do 24). Razem 41 km/dzień przy 17 kWh/100 km,
- **dzień w trasie (2 razy w miesiącu):** 150 km autostradą (23 kWh/100 km), szybkie ładowanie do 80%, 150 km powrotu.

Stres starzenia doby mnożymy przez liczbę dni. Raz w miesiącu aktualizujemy SOH, które zmienia pojemność i rezystancje w kolejnym miesiącu. Każda strategia przejeżdża ten sam dystans. Dokładność tej metody sprawdza E19: symulacja każdego z 3650 dni zmienia SOH po 10 latach o mniej niż 0,1 p.p.

Klimaty (sinusoida roczna i dobowa, przybliżenie średnich klimatycznych):

| Klimat | Średnia | Styczeń | Lipiec | Amplituda dobowa |
|---|---|---|---|---|
| Opole | 8,5°C | −2°C | 19°C | ±5 K |
| Madryt | 15°C | 5,5°C | 24,5°C | ±7 K |
| Dubaj | 28°C | 19,5°C | 36,5°C | ±6 K |

Drugi wariant klimatu, `climate_profile(nazwa, 'normy')`, korzysta z norm klimatycznych 1991–2020: średniej dobowej oraz średniego maksimum i minimum w każdym miesiącu. Średnia i amplituda dobowa (połowa różnicy maksimum i minimum) są interpolowane liniowo między środkami miesięcy (`climate_mean.m`). Źródła: IMGW-PIB (Opole), AEMET (Madryt, stacja Retiro), NOAA (Dubaj, lotnisko międzynarodowe). Średnie roczne z norm wynoszą 9,6°C, 15,4°C i 28,5°C. E20 sprawdza, jak różnica między sinusoidą a normami zmienia wyniki.

---

## 6. Wyniki

### E01. Charakterystyki modelu

![OCV i potencjał anody](../figures/e01_ocv_anode.png)
![Rezystancja](../figures/e01_resistance.png)
![Mapa prądu bez litowania](../figures/e01_plating_map.png)
![Starzenie kalendarzowe](../figures/e01_calendar_map.png)
![Kształt V](../figures/e01_v_shape.png)

### E02. Szybkie ładowanie od 20 do 80%

| Strategia | 0°C: czas / T_c,max | 25°C | 35°C | litowanie przy 0°C |
|---|---|---|---|---|
| CC | 22,6 min / 30,7°C | 22,6 / 39,4 | 22,6 / 45,1 | 2582 ppm |
| PI | 22,6 / 32,1 | 22,6 / 35,4 | 22,6 / 36,6 | 2582 ppm |
| GS | 22,6 / 32,0 | 22,6 / 34,8 | 22,6 / 36,6 | 2582 ppm |
| GS-SAFE | 22,6 / 30,5 | 22,6 / 32,2 | 22,6 / 36,4 | 2582 ppm |
| STD-90 | **46,7** / 22,3 | 22,7 / 35,3 | 22,7 / 36,3 | 47 ppm |
| **LIFE** | **21,7** / 31,5 | 21,0 / 32,2 | 21,1 / 32,3 | **0** |

Przy 0°C LIFE zużywa 1,23 kWh z baterii na podgrzanie w trasie i dojeżdża z SOC 18% zamiast 20%. Mimo to ładuje się do 80% w 21,7 min zamiast 46,7 min, czyli 2,1× szybciej niż typowy BMS, i w ogóle nie lituje anody. Strategie bez limitu anody tracą przy 0°C około 2600 ppm pojemności na jedną sesję. To około 24× więcej niż LIFE.

![Sesja 0°C](../figures/e02_session_0C.png)
![Sesja 35°C](../figures/e02_session_35C.png)
![Zestawienie](../figures/e02_summary.png)

### E03. Gain scheduling

| ρ = T_s − T_chill | ω_c PI [mrad/s] | ω_c GS [mrad/s] | PM PI | PM GS |
|---|---|---|---|---|
| 6 K | 0,88 | 2,61 | 92,9° | 88,8° |
| 10 K | 1,51 | 2,61 | 91,3° | 88,8° |
| 17 K (punkt projektowy) | 2,61 | 2,61 | 88,8° | 88,8° |

Przy stałych nastawach pulsacja odcięcia maleje proporcjonalnie do ρ, czyli przy ρ = 6 K regulator PI jest 3× wolniejszy. GS utrzymuje ω_c stałe w zakresie ρ ≥ 5,7 K. Poniżej harmonogram nasyca się na k = 3. Porównanie nieliniowe (sesja od 25 do 80% jak na wykładzie): T_c,max PI/GS = 34,11/33,73°C (15°C), 35,29/34,71°C (25°C), 36,17/35,92°C (35°C).

![Bode](../figures/e03_bode_gs.png)
![Zakłócenie](../figures/e03_disturbance.png)
![Sesja jak na wykładzie, 35°C](../figures/e03_lecture_session_35C.png)
![Sterowanie PI i GS, 25°C](../figures/e03_lecture_u_25C.png)

### E04. Temperatura szybkiego ładowania

Gdy bateria ma 5°C, strategia bez limitu anody traci 2253 ppm na sesję. LIFE traci 35 ppm za cenę +8,4 min ładowania. Powyżej około 33°C ładowanie hamuje nadzór termiczny. W oknie 17,5 do 30°C LIFE ładuje się najkrócej (21 min) i bez litowania.

![Temperatura ładowania](../figures/e04_charge_temperature.png)

### E05. 10 lat eksploatacji (wynik główny)

| SOH po 10 latach | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---|---:|---:|---:|---:|---:|
| Opole | 83,6% | 87,3% | 89,3% | 89,1% | 89,1% |
| Madryt | **79,9%** ✗ | 83,4% | 86,1% | 85,6% | 85,6% |
| Dubaj | **64,4%** ✗ | **68,8%** ✗ | **76,4%** ✗ | **80,5%** ✓ | **81,5%** ✓ |

| Koszt (Dubaj) | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---|---:|---:|---:|---:|---:|
| energia termiczna [kWh/rok] | 29 | 31 | 167 | 417 | 458 |
| średni SOC [%] (zapas zasięgu) | 96,4 | 86,6 | 68,1 | 58,8 | 59,1 |
| docelowy SOC ładowania AC [%] | 100 | 90 | 79 | 69 (średnio) | 70 (średnio) |

LIFE-PRO różni się od LIFE-ADAPT tylko chłodzeniem na postoju bez ładowarki. Chłodzenie włącza się, gdy rdzeń przekroczy 33°C (próg 32°C z histerezą 1 K). W Opolu i Madrycie pakiet na postoju nie osiąga tej temperatury, więc obie strategie dają ten sam wynik. W Dubaju chłodzenie postojowe dodaje 1,0 p.p. SOH za 41 kWh/rok.

Najważniejsze obserwacje:

- **W gorącym klimacie dominuje starzenie kalendarzowe:** w Dubaju STD-100 traci 22,2% kalendarzowo. LIFE-ADAPT ogranicza to do 11,8% przez niższy SOC postoju i chłodzenie z sieci, gdy auto stoi z wtyczką.
- **W zimnym klimacie problemem jest litowanie:** w Opolu STD-100 traci 3,6% przez litowanie przy zimowym ładowaniu AC do 100%. LIFE ma 0% litowania we wszystkich klimatach.
- **Pętla adaptacyjna rozdziela ochronę tam, gdzie jest potrzebna:** w Opolu i Madrycie λ spada do 0 (SOC do 85%, komfort). W Dubaju λ przekracza 0,95 po 3 latach i do końca pozostaje przy nasyceniu λ = 1. To typowy przykład nasycenia elementu wykonawczego: cel 82% nie jest osiągalny, ale 80% tak.
- **Uczciwy koszt:** 80% SOH w Dubaju kosztuje około 420 kWh/rok energii termicznej (około 10% energii jazdy) i średni SOC 59%.

Uwaga do T_c,max: w Dubaju pakiet nagrzewa się do około 41,5°C na parkingu bez wtyczki (otoczenie 42°C). To nie jest efekt ładowania, a BTMS nie działa w uśpieniu. Rozwiązanie opisuje eksperyment E11.

![SOH](../figures/e05_soh_trajectories.png)
![Rozkład strat](../figures/e05_loss_breakdown.png)
![Pętla adaptacyjna](../figures/e05_adaptive_loop.png)
![Koszty](../figures/e05_costs.png)

---

## 7. Odporność i walidacja

### E06. Monte Carlo (Madryt, 50 losowych pakietów)

Regulator zna tylko parametry nominalne. „Rzeczywisty” pakiet ma losowe:

- k_cal, k_cyc × lognormal(σ = 0,3),
- E_a,cal ± 5%,
- R ± 15%, G_cs, G_cool ± 20%,
- k_pl × 0,5…2,
- klimat ± 2 K,
- **strukturę** degradacji cyklicznej: √FEC albo liniową (z p. 50%, motywacja: E08).

| Strategia | średnie SOH | odch. std. | min | spełnia cel 80% |
|---|---:|---:|---:|---:|
| STD-90 | 82,4% | 3,95 p.p. | 71,4% | 76% |
| LIFE | 86,1% | 3,16 p.p. | 78,4% | 94% |
| LIFE-ADAPT | 85,7% | 2,86 p.p. | 79,8% | 98% |

Strategie w pętli otwartej dziedziczą całą niepewność modelu starzenia. LIFE-ADAPT mierzy SOH i koryguje parametry ładowania, więc zawęża rozkład. To jest istota sterowania odpornego przez sprzężenie zwrotne.

![Monte Carlo](../figures/e06_monte_carlo_madryt.png)

### E07. Identyfikacja online RLS

Model ARX y[k] = a·y[k−1] + b₀I[k] + b₁I[k−1] (y = U − OCV) jest dokładny dla ECM 1RC. Parametry: R₀ = b₀, τ = −Δt/ln a, R₁ = (b₁ + a·b₀)/(1 − a). W 30. minucie rezystancje rosną skokowo o 30%.

| parametr | prawda (przed) | RLS 0,995 (przed) | prawda (po) | RLS 0,995 (po) | RLS 1,0 (po) |
|---|---:|---:|---:|---:|---:|
| R0 [mOhm] | 17,41 | 17,22 | 23,29 | 23,17 | 19,95 |
| R1 [mOhm] | 9,67 | 7,77 | 12,94 | 12,12 | 11,00 |
| tau [s] | 40,00 | 25,27 | 40,00 | 33,92 | 39,79 |

Estymator bez zapominania (λ = 1) nie nadąża za zmianą, bo „pamięta” całą historię. Zapominanie jest warunkiem adaptacji. Estymaty R₁ i τ są obciążone, ponieważ szum pomiaru trafia do regresora y[k−1] (błąd typu errors-in-variables w ARX).

![RLS](../figures/e07_rls_identification.png)

### E08. Dane NASA B0005

Dane: ogniwo 18650 (2 Ah), cykle w 24°C, 168 rozładowań. Model Q(n) = Q₀ − b·nᶻ dopasowany na 70% cykli i sprawdzony na pozostałych 30%:

| model | RMSE uczenie [mAh] | RMSE test [mAh] |
|---|---:|---:|
| dopasowane z = 1,54 | 21,6 | 138,0 |
| z = 0,5 (pierwiastek) | 53,9 | 80,7 |
| z = 1 (liniowy) | 31,3 | 31,6 |

Najlepiej na danych testowych wypada model liniowy (z = 1). Dopasowany wykładnik z = 1,54 dobrze opisuje dane uczące, ale gorzej prognozuje. Ogniwo NASA, cyklowane głęboko (do 2,7 V) prądem 2 A, starzeje się raczej liniowo niż pierwiastkowo. Dlatego w analizie Monte Carlo (E06) dopuszczamy oba kształty degradacji cyklicznej. Pętla adaptacyjna nie zakłada kształtu krzywej: reaguje na zmierzone SOH.

![NASA](../figures/e08_nasa_B0005.png)

### E09. Simulink i MATLAB

Model `simulink/btms_life_simulink.slx` buduje skrypt `build_btms_simulink.m`. Harmonogram GS to standardowy blok *1-D Lookup Table*. Bloki MATLAB Function wywołują te same funkcje co skrypty. Sesja LIFE przy 0°C: Simulink i MATLAB wykonują po 1544 kroki. Największe różnice wynoszą |ΔT_c| = 5,0·10⁻⁷ K, |ΔT_s| = 7,5·10⁻⁷ K i |Δu| = 7,4·10⁻⁷. Prąd i SOC są identyczne. Czas ładowania: 25,7 min w obu narzędziach. Różnice wynikają tylko z interpolacji tablicy GS i są pomijalne. Drugi model Simulinka, zbudowany wyłącznie ze standardowych bloków, opisuje E22.

![Simulink](../figures/e09_simulink_diagram.png)
![Simulink i MATLAB](../figures/e09_simulink_vs_matlab_0C.png)

### E10. Stabilność odporna pętli chłodzenia

Stan układu zamkniętego to $x = [T_c,\ T_s,\ \hat T_c,\ z]^T$, a jego macierz $A(\rho, u_0, \delta)$ zależy od punktu pracy i odchyłek parametrów δ. Jeśli istnieje jedna macierz $P \succ 0$, dla której

$$A_i^T P + P A_i + 2\alpha P \prec 0 \qquad \text{dla każdego wariantu } i,$$

to $V(x) = x^T P x$ maleje co najmniej jak $e^{-2\alpha t}$ przy dowolnie szybkich zmianach ρ i u₀. Problem jest wypukły. Rozwiązuje go metoda elipsoidy napisana od podstaw, a największe α wyznacza bisekcja.

| regulator | warianty | wspólna P | gwarantowane α |
|---|---:|---|---:|
| PI | 952 | istnieje | 1,41·10⁻⁴ 1/s |
| GS | 952 | istnieje | 1,05·10⁻⁴ 1/s |

Warianty obejmują ρ od 4 do 20 K, u₀ równe 0 i 1 oraz wszystkie kombinacje odchyłek: G_cs i G_cool ±20%, pojemności cieplne ±10%, G_amb ±50%. Warunek sprawdzono na siatce ρ co 0,5 K (powyżej 14 K co 1 K).

Najgorszy szczyt funkcji wrażliwości wynosi 1,07, a najmniejszy dopuszczalny czas opóźnienia 6,2 min (200 losowych zestawów parametrów na punkt pracy).

Analiza uwzględnia ograniczenie mocy chłodzenia. Od ρ = 13,8 K odbiór ciepła osiąga 6,5 kW i wzmocnienie obiektu przestaje rosnąć, więc pulsacja odcięcia w punkcie projektowym ρ = 17 K wynosi 2,33 mrad/s. Analiza E03 pomija to ograniczenie i podaje 2,61 mrad/s. Dla ρ od 6 do 13,8 K obie analizy są zgodne (2,61 mrad/s).

![Stabilność odporna](../figures/e10_robust_stability.png)

### E11. Ochrona baterii na postoju

W Dubaju auto stoi 9,5 godziny dziennie bez ładowarki przy temperaturze do 42,5°C. LIFE-PRO chłodzi wtedy pakiet energią z baterii, dopóki SOC przekracza 30%. Próg 32°C ma histerezę ±1 K.

| Dubaj | LIFE-ADAPT | LIFE-PRO |
|---|---:|---:|
| SOH po 10 latach | 80,5% | 81,5% |
| najwyższa Tc w pracy | 41,5°C | 33,0°C |
| miesiące z Tc powyżej 40°C | 30 | 0 |
| energia układu termicznego | 417 kWh/rok | 458 kWh/rok |

W Opolu i Madrycie próg nie jest przekraczany, więc obie strategie dają ten sam wynik. Niższy próg dalej poprawia trwałość: 26°C daje 82,5% kosztem 542 kWh/rok.

![Ochrona na postoju](../figures/e11_parking_protection.png)

### E12. Wkład kolejnych mechanizmów

Mechanizmy dodawane są po kolei do strategii STD-100. Zmiana SOH po 10 latach w punktach procentowych:

| Mechanizm | Opole | Madryt | Dubaj |
|---|---:|---:|---:|
| docelowy SOC 79% zamiast 100% | +5,2 | +4,7 | +7,2 |
| ładowanie kończone przed wyjazdem | +0,8 | +1,3 | +2,4 |
| limit anody i podgrzewanie | −1,0 | −0,7 | −0,4 |
| chłodzenie GS w jeździe | +0,7 | +0,8 | +1,7 |
| chłodzenie przy ładowarce | 0,0 | 0,0 | +1,2 |
| pętla SOH | −0,2 | −0,5 | +4,1 |
| chłodzenie postojowe | 0,0 | 0,0 | +1,0 |

Przy SOC do 79% litowanie w codziennej eksploatacji już nie występuje, więc limit anody i podgrzewanie nie zwiększają trwałości. Podgrzany pakiet szybciej traci pojemność przez wzrost SEI, co kosztuje od 0,4 do 1,0 p.p. Zyskiem jest czas: 22 zamiast 47 minut ładowania przy 0°C (E02), bez ryzyka litowania przy pełniejszej baterii. W Opolu i Madrycie pętla SOH oddaje część trwałości jako zasięg, podnosząc docelowy SOC do 85%. Wkład zależy od kolejności dodawania.

![Wkład mechanizmów](../figures/e12_ablation.png)

### E13. Czas do 80% SOH i koszt

| Lata do 80% SOH | STD-100 | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---|---:|---:|---:|---:|---:|
| Opole | 13,0 | 19,4 | ponad 25 | ponad 25 | ponad 25 |
| Madryt | 9,9 | 13,5 | 17,7 | 16,7 | 16,7 |
| Dubaj | 4,1 | 5,1 | 7,7 | 10,5 | 11,6 |

Koszt na 100 km to cena pakietu podzielona przez czas do 80% SOH, powiększona o energię układu termicznego i podzielona przez roczny przebieg 21,2 tys. km. Założenia: 600 zł za kWh pojemności i 1 zł za kWh energii. Wartości powyżej 10 lat są ekstrapolacją modelu starzenia.

![Trwałość i koszt](../figures/e13_service_life.png)

### E14. Analiza wrażliwości

Jeden parametr obiektu albo sposobu użytkowania zmienia się przy niezmienionym regulatorze. Najsilniej działa liczba szybkich ładowań: przejście z 0 na 8 w miesiącu zmienia SOH o 9,4 p.p. przy STD-90 i o 6,3 p.p. przy LIFE-ADAPT. Pętla SOH zmniejsza wrażliwość na każdy z ośmiu parametrów i w żadnym wariancie SOH nie spada poniżej 82,5%.

![Wrażliwość](../figures/e14_sensitivity.png)

### E15. Awaria układu chłodzenia

Podczas szybkiego ładowania przy 35°C sprawność chłodzenia θ spada skokowo, na przykład przez awarię pompy. Sterownik zna tylko model nominalny (θ = 1). Pomiar $T_s$ zawiera szum o odchyleniu 0,05 K.

| Układ | Zasada |
|---|---|
| GS | gain scheduling bez nadzoru prądu |
| GS-SAFE | GS ze sprzężeniem w przód, prąd maleje od 36,5°C |
| SMC | regulator ślizgowy zamiast GS, ten sam nadzór prądu |
| ADAPT | GS-SAFE z estymacją θ, nastawami dzielonymi przez $\hat\theta$ i prądem dobranym do sprawności |

**Regulator ślizgowy.** Powierzchnia ślizgowa $s = T_s - (T_{ref} - \dot Q_{gen}/G_{cs})$, sterowanie

$$u = u_{eq} + K\,\mathrm{sat}(s/\varphi), \qquad K = 1,\ \varphi = 0{,}8\ \mathrm{K}.$$

Człon $u_{eq}$ wynika z modelu nominalnego. Spadek sprawności do θ jest skompensowany, gdy $K > (1/\theta - 1)u_{eq}$, o ile u nie osiąga 1. Warstwa graniczna φ usuwa drgania sterowania.

**Estymacja sprawności.** Bilans powierzchni całkowany w oknie 10 s daje regresję $y = \theta\,\varphi_k$:

$$\varphi_k = \int \dot Q_{nom}(u, T_s)\,dt, \qquad y = \int \left[G_{cs}(\hat T_c - T_s) - G_{amb}(T_s - T_a)\right]dt - C_s\,\Delta T_s.$$

Estymator RLS ma współczynnik zapominania 0,9. Alarm pojawia się, gdy $\hat\theta < 0{,}7$ w trzech kolejnych oknach.

**Dobór prądu.** Ciepło może odebrać chłodzenie albo pojemność cieplna pakietu do końca ładowania. Z czasu $t = \Delta SOC\,Q/I$ wynika równanie kwadratowe

$$I^2R = \dot Q_s(\hat\theta) + \frac{C\,(T_{max} - T_c)}{\Delta SOC\,Q}\,I, \qquad T_{max} = 36\ ^\circ\mathrm{C}.$$

| 200 losowych awarii | GS | GS-SAFE | SMC | ADAPT |
|---|---:|---:|---:|---:|
| średnia Tc,max | 39,2°C | 36,5°C | 35,3°C | 34,7°C |
| najwyższa Tc,max | 47,6°C | 39,6°C | 39,5°C | 36,2°C |
| przypadki powyżej 40°C | 34% | 0% | 0% | 0% |
| mediana czasu ładowania | 22,7 min | 22,7 min | 22,7 min | 23,4 min |
| najdłuższe ładowanie | 22,7 min | 36,2 min | 34,2 min | 49,2 min |

Losowane są sprawność po awarii (od 0,05 do 0,65), chwila awarii, temperatura otoczenia (od 15 do 40°C), rezystancje ±15%, Gcs i Gcool ±20%. Alarm pojawia się w 96% przypadków, z medianą 70 s. Pozostałe to pakiety z łagodną awarią, w których sprawność nie spada wyraźnie poniżej progu.

- Sam nadzór temperatury wystarcza, aby nie przekroczyć 40°C. Adaptacja daje dodatkowe 3,4 K zapasu w najgorszym przypadku kosztem dłuższego ładowania.
- SMC najlepiej trzyma temperaturę, dopóki chłodzenie ma zapas mocy. Przy dużej awarii u osiąga 1 i dalej pomaga tylko mniejszy prąd.
- W pakietach bez awarii fałszywy alarm pojawia się w 5% przypadków, bo estymator nie odróżnia słabszego chłodzenia od błędu pozostałych parametrów.
- W pierwszych minutach estymata jest zawyżona do około 115%, bo obserwator startuje przed ustaleniem się strat polaryzacyjnych.

![Awaria chłodzenia](../figures/e15_fault_tolerance.png)

### E16. Pomiar pojemności w BMS

Pętla SOH potrzebuje co miesiąc pomiaru pojemności. BMS nie zna jej wprost. W każdym oknie ładowania z postojem przed i po odczytuje OCV, zamienia je na SOC przez odwróconą charakterystykę OCV(SOC) i liczy (Plett 2015, tom II):

$$\hat Q = \frac{\int I_{pom}\, dt}{SOC_2 - SOC_1}$$

Model pomiaru (`capacity_estimator.m`): 8 okien w miesiącu od 30 do 80% SOC, szum napięcia 5 mV, losowy błąd całki prądu 0,5% w oknie i stały błąd wzmocnienia czujnika prądu.

| szerokość okna SOC | napięcie ±2 mV | ±5 mV | ±10 mV |
|---|---:|---:|---:|
| 20 p.p. | 0,61 p.p. | 1,48 p.p. | 2,90 p.p. |
| 50 p.p. | 0,36 p.p. | 0,79 p.p. | 1,58 p.p. |
| 70 p.p. | 0,23 p.p. | 0,39 p.p. | 0,74 p.p. |

Odchylenie miesięcznego pomiaru SOH maleje z szerokością okna i dokładnością napięcia. Wąskie okno w płaskim fragmencie OCV wzmacnia błąd napięcia kilkukrotnie. Estymator RLS w pętli SOH uśrednia ten szum.

| LIFE-ADAPT, Dubaj | rzeczywisty SOH po 10 latach | SOH według BMS |
|---|---:|---:|
| pomiar idealny z szumem 0,5 p.p. | 80,5% | 80,4% |
| BMS, czujnik prądu bez błędu | 80,5% | 80,1% |
| BMS, czujnik prądu −2% | 80,9% | 78,8% |
| BMS, czujnik prądu +2% | **79,6%** | 80,8% |

Błąd losowy pomiaru nie zmienia wyniku. Błąd wzmocnienia czujnika prądu przenosi się na pomiar wprost, bo uśrednianie usuwa tylko błędy losowe. Czujnik zawyżający prąd o 2% sprawia, że BMS „widzi” zdrowszą baterię, zmniejsza ochronę (średnie λ 0,68 zamiast 0,78) i rzeczywisty SOH spada do 79,6%. Sprzężenie zwrotne jest tak dokładne jak pomiar. Czujnik prądu wymaga więc kalibracji lepszej niż 1% albo zapasu w trajektorii odniesienia.

![Pomiar pojemności](../figures/e16_soh_estimation.png)

### E17. Model starzenia na tle literatury

| starzenie kalendarzowe po 10 latach, SOC 50% | 10°C | 25°C | 35°C | 45°C |
|---|---:|---:|---:|---:|
| Schmalstieg i in. 2014 | 4,2% | 14,4% | 30,9% | 62,9% |
| model projektu | 2,6% | 9,0% | 19,2% | 39,2% |
| poprzednia wersja modelu (bez wykładnika 1/z) | 3,7% | 9,0% | 15,4% | 25,6% |

Model projektu ma kształt modelu źródłowego w całym zakresie (stosunek 0,623, test T19). Poprzednia wersja zaniżała wpływ temperatury, co w Dubaju dawało zbyt optymistyczne wyniki.

| SOH po 10 latach | model projektu | starzenie kalendarzowe jak w źródle |
|---|---:|---:|
| Madryt, STD-90 | 83,4% | 78,5% |
| Madryt, LIFE-ADAPT | 85,6% | 81,9% |
| Dubaj, STD-90 | 68,8% | 56,9% |
| Dubaj, LIFE-ADAPT | 80,5% | 74,2% |
| Dubaj, LIFE-PRO | 81,5% | 75,9% |

Przy starzeniu jak w źródle LIFE-ADAPT nadal spełnia cel w Madrycie, gdzie STD-90 już nie. W Dubaju pętla nasyca się na λ = 1 i cel 80% wymagałby dodatkowych środków: niższego SOC postoju, niższego progu chłodzenia postojowego albo większej mocy chłodzenia. Przewaga strategii LIFE nad typowym BMS rośnie z intensywnością starzenia: w Dubaju z 11,7 do 17,3 p.p.

![Literatura](../figures/e17_aging_literature.png)

### E18. Pakiet z modułów chłodzonych szeregowo

Model opisuje punkt 2.4. Pakiet ma 4 moduły o pojemności rozrzuconej o 1% (rozkład normalny, ziarno 18). Szybkie ładowanie LIFE przy 35°C:

| przepływ cieczy | 5 l/min | 10 l/min | 20 l/min | 40 l/min |
|---|---:|---:|---:|---:|
| różnica temperatur rdzeni modułów, stały kierunek | 10,2 K | 5,1 K | 2,6 K | 1,3 K |
| różnica temperatur, rewersja co 120 s | 3,1 K | 1,5 K | 0,8 K | 0,4 K |

Różnica temperatur maleje odwrotnie proporcjonalnie do przepływu. Kryterium 5 K, często przyjmowane w literaturze BTMS, spełnia przepływ od około 10 l/min. Rewersja co 120 s zmniejsza różnicę ponad 3 razy, bo moduły nie zdążają osiągnąć stanu ustalonego (stała czasowa około 7 min). Krótszy okres daje mniejszą różnicę: 0,2 K przy 30 s i 2,5 K przy 1200 s. Utrata pojemności najbardziej obciążonego modułu w sesji spada ze 139 do 130 ppm.

| SOH pakietu po 10 latach | model skupiony | 4 moduły | 4 moduły, rewersja 120 s |
|---|---:|---:|---:|
| Madryt, STD-90 | 83,4% | 83,4% | 83,4% |
| Madryt, LIFE-ADAPT | 85,6% | 85,5% | 85,6% |
| Dubaj, STD-90 | 68,8% | 68,7% | 68,8% |
| Dubaj, LIFE-ADAPT | 80,5% | 80,3% | 80,5% |
| Dubaj, LIFE-PRO | 81,5% | 81,4% | 81,5% |

Gradient temperatury obniża SOH pakietu o 0,1 do 0,2 p.p. Strata jest mała, bo gradient powstaje tylko przy aktywnym chłodzeniu, a większość starzenia to starzenie kalendarzowe na postoju. Rewersja przepływu usuwa tę stratę. W Dubaju z LIFE-PRO rdzeń najcieplejszego modułu osiąga w pracy 33,8°C zamiast 33,0°C, a z rewersją 33,0°C. Wymaganie 4 jest więc spełnione także dla najcieplejszego modułu. Mocniejsze moduły kończą z SOH wyższym o 2,1 p.p. Pakiet nie wykorzysta tego zapasu bez aktywnego balansowania. Model skupiony jest więc wystarczający dla wniosków projektu przy przepływie 20 l/min.

![Pakiet z modułów](../figures/e18_module_uniformity.png)

### E19. Weryfikacja metody wieloskalowej

Symulacja 10 lat (E05) liczy w każdym miesiącu dwie doby reprezentatywne. E19 liczy ten sam układ dzień po dniu: 3650 dób z temperaturą otoczenia danego dnia, ze stanem przenoszonym z doby na dobę i z dwoma dniami w trasie w miesiącu.

| SOH po 10 latach | doby reprezentatywne | każdy dzień | różnica |
|---|---:|---:|---:|
| Opole, STD-90 | 87,33% | 87,31% | −0,02 p.p. |
| Opole, LIFE-ADAPT | 89,09% | 89,02% | −0,07 p.p. |
| Madryt, STD-90 | 83,44% | 83,42% | −0,01 p.p. |
| Madryt, LIFE-ADAPT | 85,57% | 85,49% | −0,09 p.p. |
| Dubaj, STD-90 | 68,82% | 68,78% | −0,04 p.p. |
| Dubaj, LIFE-ADAPT | 80,50% | 80,42% | −0,08 p.p. |
| Dubaj, LIFE-PRO | 81,52% | 81,47% | −0,05 p.p. |

Błąd metody wieloskalowej nie przekracza 0,09 p.p. Energia układu termicznego różni się o mniej niż 1%, a przebieg λ jest praktycznie ten sam. Różnica ma zawsze ten sam znak. Starzenie rośnie wykładniczo z temperaturą, więc średnie starzenie dni o różnej temperaturze jest nieco większe niż starzenie w dniu o temperaturze średniej (nierówność Jensena). Symulacja każdego dnia trwa kilkanaście razy dłużej. Metoda wieloskalowa nie zmienia żadnego wniosku projektu.

![Metoda wieloskalowa](../figures/e19_multiscale_check.png)

### E20. Model klimatu na tle norm 1991–2020

Sinusoida z rozdziału 5.2 jest przybliżeniem. E20 porównuje ją z normami klimatycznymi 1991–2020 i powtarza symulację 10 lat z temperaturą z norm.

| Klimat | Źródło norm | Średnia roczna: normy | Średnia roczna: model | RMSE średnich miesięcznych | Amplituda dobowa: model i normy |
|---|---|---:|---:|---:|---:|
| Opole | IMGW-PIB, Opole | 9,57°C | 8,45°C | 1,19 K | 5,0 i 4,6 K |
| Madryt | AEMET, Madrid Retiro | 15,42°C | 14,96°C | 1,31 K | 7,0 i 5,0 K |
| Dubaj | NOAA, Dubai International Airport | 28,48°C | 27,96°C | 1,13 K | 6,0 i 5,2 K |

Sinusoida jest w Opolu o około 1,1 K za zimna, w Madrycie zaniża lato o 1,7 K, a w Dubaju lekko zawyża lipiec i zaniża jesień. Amplituda dobowa modelu jest większa niż w normach, najbardziej w Madrycie.

| SOH po 10 latach | sinusoida | normy 1991–2020 | różnica | energia BTMS: sinusoida i normy |
|---|---:|---:|---:|---:|
| Opole, STD-90 | 87,33% | 87,27% | −0,06 p.p. | 2 i 2 kWh/rok |
| Opole, LIFE-PRO | 89,09% | 88,63% | −0,46 p.p. | 19 i 18 kWh/rok |
| Madryt, STD-90 | 83,44% | 83,28% | −0,15 p.p. | 3 i 4 kWh/rok |
| Madryt, LIFE-PRO | 85,57% | 85,25% | −0,32 p.p. | 16 i 15 kWh/rok |
| Dubaj, STD-90 | 68,82% | 68,37% | −0,45 p.p. | 31 i 29 kWh/rok |
| Dubaj, LIFE-ADAPT | 80,50% | 80,34% | −0,16 p.p. | 417 i 438 kWh/rok |
| Dubaj, LIFE-PRO | 81,52% | 81,28% | −0,25 p.p. | 458 i 478 kWh/rok |

LIFE-ADAPT ma w Opolu i Madrycie ten sam wynik co LIFE-PRO. Klimat z norm obniża SOH najwyżej o 0,46 p.p., bo jest nieco cieplejszy. LIFE-PRO spełnia wymaganie 80% we wszystkich klimatach także z normami. W Dubaju pętla adaptacyjna kompensuje cieplejszy klimat większą energią chłodzenia, dlatego spadek SOH jest tam mniejszy niż przy STD-90. Wnioski projektu nie zależą od modelu klimatu.

![Klimat z norm](../figures/e20_climate_normals.png)

### E21. Szybkie ładowanie na tle samochodów seryjnych

Ładowanie od 10 do 80% SOC przy 25°C, pakiet w temperaturze otoczenia, bez dojazdu. Dane samochodów pochodzą z EV Database. Są to szacunki dla warunków optymalnych, a nie pomiary tego projektu.

| Pojazd | Pojemność użytkowa | Czas 10–80% | Moc średnia | Moc największa | Średni C-rate |
|---|---:|---:|---:|---:|---:|
| model, STD-90 | 60,5 kWh | 26,2 min | 104 kW | 116 kW | 1,72C |
| model, LIFE | 60,5 kWh | 24,5 min | 111 kW | 119 kW | 1,84C |
| MG4 Electric 64 kWh (NMC) | 61,7 kWh | 25 min | 107 kW | 142 kW | 1,73C |
| CUPRA Born 58 kWh (NMC) | 58,0 kWh | 34 min | 75 kW | 124 kW | 1,29C |
| Tesla Model 3 RWD 2025 (LFP) | 60,0 kWh | 24 min | 110 kW | 175 kW | 1,83C |

Czas i średnia moc ładowania modelu mieszczą się w zakresie samochodów seryjnych z baterią podobnej wielkości. Największa moc modelu jest mniejsza, bo prąd ładowarki ograniczono do 300 A. STD-90 zmniejsza prąd od 70% SOC według profilu z wykładu. LIFE utrzymuje pełny prąd do 80%, bo przy 25°C limit potencjału anody pozwala na 1,85C. Model nie jest więc ani zbyt optymistyczny, ani zbyt ostrożny.

![Samochody seryjne](../figures/e21_charging_benchmark.png)

### E22. Model Simulink ze standardowych bloków

Model `simulink/btms_bloki.slx` buduje skrypt `build_btms_blocks.m`. Model nie zawiera bloków MATLAB Function. Każde równanie jest złożone ze standardowych bloków: Integrator, Gain, Sum, Product, Math Function, MinMax, Saturation, Switch, Memory, Transfer Fcn, Clock, 1-D Lookup Table, Compare To Constant i Logical Operator. Stan obiektu, czyli T_c, T_s, SOC, V_1, estymata T̂_c i stan integratora regulatora, całkują bloki Integrator w czasie ciągłym (solver ode45). Charakterystyki nieliniowe, czyli OCV, potencjał anody, zależność rezystancji od temperatury według prawa Arrheniusa, harmonogram GS i czynniki przyspieszenia starzenia, są tablicami 1-D Lookup Table na gęstej siatce (`btms_blocks_params.m`). Test T27 sprawdza, że tablice starzenia odtwarzają `aging_stress` z błędem interpolacji poniżej 0,5%.

Model obejmuje całą sesję z rozdziału 5.1: 15 min jazdy autostradą do ładowarki i ładowanie od SOC przy podłączeniu do 80%.

| Podsystem | Bloki | Równanie |
|---|---|---|
| Tryb pracy | Clock, Compare To Constant, Switch, Transfer Fcn, Lookup Table OCV | do t_dojazdu jazda: I = −(P_jazdy + P_aux)/(n_s OCV), potem prąd z regulatora ładowania |
| Regulator prądu ładowania | Lookup Table, Product, MinMax, Switch | I = min(I_ładowarki, I_profil, I_term, I_tablica, I_anoda, I_CV) |
| Regulator temperatury GS-PI | Lookup Table k(ρ), Product, Sum, Saturation, logika anti-windup, Switch grzania i Tref | u = sat(K_p e + z + FF), ż = K_i e, gdy brak nasycenia. W jeździe Tref jazdy i podgrzewanie, przy podłączeniu zerowanie integratora |
| Pakiet 96s50p | Integrator, Gain, Product, MinMax, Saturation | model 1RC, φ_an = U_an − I R_an, chłodzenie i grzanie, dwa węzły cieplne |
| Obserwator Tc | Integrator, Product, Gain | C_c dT̂_c/dt = Q̂_gen − G_cs (T̂_c − T_s) |
| Starzenie w sesji | Lookup Table, Product, Integrator, Math Function pow, Bias | t_eq i FEC_eq jak w `aging_stress`, ΔQ = k_cal((t_ref + t_eq)^0,75 − t_ref^0,75) + k_cyc((F_ref + FEC_eq)^0,5 − F_ref^0,5) + Q_pl |
| Monitor wymagań | Switch, MinMax, Memory, Integrator, Logical Operator | T_c,max i φ_min w ładowaniu, czas z T_c > 40°C i z φ < 0, wskaźnik spełnienia wymagania 4 |
| Rezystancje (w trzech podsystemach) | Lookup Table, Product, Gain, Bias | R = R_ref f_T(T) (1 + 0,2 (0,5 − SOC)) (1 + 2,5 (1 − SOH)) |

Bloki Display na schemacie głównym pokazują po symulacji czas ładowania, T_c,max, φ_min, energię układu termicznego, litowanie, utratę pojemności w sesji i wskaźnik wymagania 4. Skrypt MATLAB całkuje niejawną metodą Eulera z krokiem 1 s, a model blokowy solverem o zmiennym kroku. Są to więc dwie niezależne implementacje tych samych równań.

| Sesja | Dojazd | Czas: bloki i skrypt | T_c,max: bloki i skrypt | φ_min: bloki i skrypt | Litowanie: bloki i skrypt | Utrata w sesji: bloki i skrypt |
|---|---:|---:|---:|---:|---:|---:|
| LIFE, 0°C | 0 | 25,72 i 25,73 min | 31,39 i 31,39°C | 14,3 i 14,3 mV | 0 i 0 ppm | 74,8 i 74,8 ppm |
| LIFE, 25°C | 0 | 21,00 i 21,00 min | 32,16 i 32,16°C | 52,6 i 52,7 mV | 0 i 0 ppm | 113,3 i 113,4 ppm |
| LIFE, 35°C | 0 | 21,00 i 21,00 min | 35,13 i 35,13°C | 51,0 i 51,1 mV | 0 i 0 ppm | 129,2 i 129,2 ppm |
| STD-90, 0°C | 0 | 67,44 i 67,47 min | 15,00 i 15,00°C | −8,0 i −8,0 mV | 40,0 i 39,9 ppm | 47,9 i 47,8 ppm |
| LIFE, −10°C | 15 min | 21,84 i 21,85 min | 31,26 i 31,26°C | 11,2 i 11,2 mV | 0 i 0 ppm | 97,5 i 97,5 ppm |
| LIFE, 0°C | 15 min | 21,71 i 21,72 min | 31,53 i 31,53°C | 50,9 i 51,0 mV | 0 i 0 ppm | 108,2 i 108,2 ppm |
| LIFE, 35°C | 15 min | 21,11 i 21,12 min | 32,30 i 32,31°C | 52,7 i 52,8 mV | 0 i 0 ppm | 129,8 i 129,8 ppm |
| STD-90, 0°C | 15 min | 46,65 i 46,67 min | 22,27 i 22,27°C | −5,0 i −5,0 mV | 46,8 i 46,9 ppm | 64,8 i 64,8 ppm |

Czas ładowania różni się najwyżej o 0,03 min, temperatura rdzenia o 0,01 K, potencjał anody o 0,1 mV, a utrata pojemności o 0,1 ppm. Model blokowy potwierdza więc niezależnie od skryptu równania obiektu, regulatorów, fazy jazdy z podgrzewaniem i modelu starzenia. Podgrzewanie w czasie jazdy podnosi φ_min LIFE przy 0°C z 14,3 do 50,9 mV i skraca ładowanie o 4 min. Model otwiera polecenie `open_model btms_bloki`. Przycisk Run sam przygotowuje parametry dla LIFE przy 0°C z dojazdem. Inną sesję ustawia `btms_blocks_params(Ta, strategia, SOH, czas_dojazdu_s)`.

Główna pętla (prąd i chłodzenie) jest poprowadzona liniami. Pozostałe sygnały przechodzą przez etykiety Goto i From o nazwach zmiennych, na przykład `[Tc]`, `[SOC]`, `[Tc_hat]`.

![Model blokowy](../figures/e22_simulink_bloki.png)
![Podsystem Pakiet 96s50p](../figures/e22_simulink_pakiet.png)
![Podsystem Regulator temperatury GS-PI](../figures/e22_simulink_regulator.png)
![Podsystem Starzenie w sesji](../figures/e22_simulink_starzenie.png)
![Bloki i skrypt](../figures/e22_simulink_blocks.png)
![Zgodność bloków i skryptu](../figures/e22_simulink_zgodnosc.png)

### E23. Front Pareto parametrów szybkiego ładowania

W strategii LIFE Tref ładowania 30°C i limit 300 A pochodzą z wykładu, a margines potencjału anody 15 mV i podgrzewanie do 22°C to założenia projektowe. E23 sprawdza, czy są to nastawy najlepsze. Sesja jest taka jak w E02: 15 min jazdy i ładowanie od 20 do 80% SOC. Siatka obejmuje 144 kombinacje czterech parametrów: limit prądu ładowarki 200, 250 i 300 A, margines potencjału anody 0, 15, 30 i 50 mV, Tref ładowania 25, 30 i 35°C oraz podgrzewanie przed ładowaniem wyłączone albo do 15, 22 i 28°C. Nastawa jest dopuszczalna, gdy sesja kończy się w 120 min, T_c,max < 40°C i litowanie wynosi poniżej 0,05 ppm. Front Pareto tworzą nastawy dopuszczalne, których nie da się poprawić w czasie ładowania bez większej utraty pojemności (`utils/pareto_front.m`, test T28).

| Otoczenie | Dopuszczalne | LIFE: czas i utrata | Front przy czasie LIFE | STD-90: czas, utrata, litowanie |
|---:|---:|---:|---:|---:|
| 0°C | 132 z 144 | 21,7 min, 108 ppm | 78 ppm | 46,7 min, 65 ppm, 47 ppm |
| 25°C | 144 z 144 | 21,0 min, 122 ppm | 102 ppm | 22,7 min, 139 ppm, 0 ppm |
| 35°C | 144 z 144 | 21,1 min, 130 ppm | 113 ppm | 22,7 min, 168 ppm, 0 ppm |

LIFE leży nad frontem o 16 do 30 ppm na sesję. Na froncie przy czasie LIFE leżą nastawy z Tref ładowania 25°C. Przy 0°C wystarcza podgrzewanie do 15°C. Mocniejsze podgrzewanie zwiększa utratę, bo wyższa temperatura przyspiesza starzenie kalendarzowe i cykliczne. Przy 0°C 12 nastaw jest niedopuszczalnych przez litowanie. Wszystkie mają zerowy margines potencjału anody i albo nie podgrzewają baterii, albo podgrzewają ją tylko do 15°C przy prądzie 300 A. Potencjał anody spada wtedy do −1,8 i −2,1 mV, a litowanie wynosi od 3 do 21 ppm. Każda nastawa z marginesem co najmniej 15 mV jest dopuszczalna, więc margines przyjęty w LIFE jest uzasadniony. STD-90 jest przy 0°C wolniejszy od LIFE o 25 min i powoduje litowanie, 47 ppm na sesję.

Nastawy z frontu (Tref ładowania 25°C, podgrzewanie do 15°C) sprawdza symulacja 10 lat strategii LIFE-PRO:

| Klimat | LIFE-PRO | LIFE-PRO z nastawami z frontu | Różnica | Energia układu termicznego |
|---|---:|---:|---:|---:|
| Opole | 89,09% | 89,68% | +0,59 p.p. | 19 i 13 kWh/rok |
| Madryt | 85,57% | 86,04% | +0,47 p.p. | 16 i 13 kWh/rok |
| Dubaj | 81,52% | 81,74% | +0,22 p.p. | 458 i 454 kWh/rok |

Nastawy z frontu poprawiają SOH po 10 latach we wszystkich klimatach i zmniejszają energię układu termicznego. Zysk jest jednak mały wobec różnicy między strategiami. O wyniku po 10 latach decyduje polityka SOC i ochrona na postoju, a nie nastawy sesji DC.

![Front Pareto](../figures/e23_charging_pareto.png)

### E24. Regulatory optymalny, odporny i adaptacyjny w tej samej próbie

Regulator chłodzenia projektu to GS-PI ze sprzężeniem w przód. E24 sprawdza, ile dają metody z teorii sterowania optymalnego, odpornego i adaptacyjnego. Siedem regulatorów pracuje z tym samym pakietem, obserwatorem i zakłóceniami (`control/design_regulators.m`, `sim/simulate_bench.m`).

**Model do syntezy.** Stan x = [T_c − T_ref, T_s − T_ref, z], gdzie dz/dt = T_c − T_ref. Punkt pracy: ρ = T_s − T_chill = 9 K, u₀ = 0,5. Wzmocnienie chłodzenia jest proporcjonalne do ρ, więc regulator liniowy widzi je jako niepewność.

| Regulator | Zasada | Nastawy |
|---|---|---|
| PI, GS | regulatory z wykładu | K_p, K_i, k = 17/ρ w granicach od 1 do 3 |
| GS-FF | GS ze sprzężeniem w przód od strat | jak w strategii LIFE |
| LQI | minimum Σ(x'Qx + Ru²) dla układu dyskretnego, dt = 1 s | wagi z reguły Brysona: 0,5 K, 60 K·s, 0,25 |
| H∞ | sprzężenie od stanu, wzmocnienie L₂ do γ | niepewność wzmocnienia ±67% i G_cs ±20% |
| SMC | powierzchnia s = T_s − (T_ref − Q/G_cs), warstwa graniczna 0,8 K | jak w E15 |
| MRAC | LQI z jednym parametrem adaptowanym | szybkość adaptacji 0,025 |

**LQI.** Wzmocnienie daje iteracja dyskretnego równania Riccatiego, wyprowadzona z zasady Bellmana:

$$K = (R + B^T X B)^{-1} B^T X A, \qquad X \leftarrow Q + A^T X A - A^T X B K$$

Iteracja zbiega po 1590 krokach do K = [−0,690; −0,160; −0,0041]. Wzmocnienia są ujemne, bo wzrost u obniża temperaturę. Test T30 sprawdza resztę równania i przykład skalarny, którego rozwiązaniem jest złoty podział. Funkcja `dlqr` z Control System Toolbox daje to samo rozwiązanie z różnicą względną 1,5·10⁻¹⁰. Projekt jej nie wymaga.

**H∞.** Niepewność wzmocnienia i przewodności G_cs to sprzężenia Δ₁ i Δ₂ o normie do 1. Regulator u = −Kx powstaje z równania

$$A^T X + X A - X\left(B_2 R^{-1} B_2^T - \gamma^{-2} B_1 B_1^T\right) X + C_1^T C_1 = 0$$

Bisekcja szuka najmniejszego γ, a stałe skale d₁ i d₂ zmniejszają konserwatyzm. Wynik γ_min = 0,876 jest mniejszy od 1. Z twierdzenia o małym wzmocnieniu wynika stabilność dla każdej, także szybkozmiennej, niepewności z tego zbioru. Gwarancja dotyczy sprzężenia od prawdziwego stanu. Pętlę z obserwatorem sprawdza osobno siatka punktów pracy i losowych pakietów.

**MRAC.** Model odniesienia x_m to pakiet nominalny z regulatorem LQI. Sterowanie i prawo adaptacji:

$$u = (1 - \theta)\, u_{LQI}, \qquad \dot\theta = \Gamma\, u_{LQI}\, e^T P B, \qquad e = x - x_m, \qquad A_m^T P + P A_m = -Q_m$$

Dla sprawności chłodzenia η funkcja V = e'Pe + η(θ − θ*)²/Γ, θ* = 1 − 1/η, ma pochodną −e'Q_m e. Uchyb od modelu maleje więc do zera, a 1/(1 − θ) jest estymatą sprawności chłodzenia. Dowód dotyczy układu bez nasycenia, szumu i opóźnienia napędu. W nasyceniu sterowania adaptacja stoi, a model odniesienia startuje ze stanu pakietu.

**Próba stanowiskowa.** Trwa 3 h przy otoczeniu 25°C. Straty zmieniają się skokowo: 1, 3, 1,5 i 1 kW w 20., 60. i 150. minucie. T_ref spada z 30 do 27°C w 90. minucie. W 120. minucie chłodzenie traci 40% sprawności. Napęd ma stałą czasową 15 s, a czujnik szum 0,05 K. Regulatory o nich nie wiedzą.

| Regulator | RMS uchybu | Największy uchyb po skoku strat | Po awarii | Najgorszy z 200 pakietów | Zmienność u na godzinę |
|---|---:|---:|---:|---:|---:|
| PI | 2,38 K | 3,85 K | 1,29 K | 5,62 K | 0,5 |
| GS | 1,88 K | 3,19 K | 0,89 K | 4,87 K | 2,4 |
| GS-FF | 0,83 K | 1,35 K | 0,94 K | 2,82 K | 1,9 |
| LQI | 0,16 K | 0,62 K | 0,20 K | 1,12 K | 32 |
| H∞ | 0,18 K | 0,55 K | 0,09 K | 1,06 K | 180 |
| SMC | 0,03 K | 0,21 K | 0,20 K | 0,81 K | 168 |
| MRAC | 0,15 K | 0,60 K | 0,13 K | 1,01 K | 38 |

Losowe pakiety mają przewodności G_cs i G_cool zmienione do ±20%, pojemności cieplne do ±10%, rezystancję do ±15%, a wymianę z otoczeniem do ±50%.

![Porównanie regulatorów](../figures/e24_regulatory.png)

**Zapasy stabilności pętli z obserwatorem**, ρ od 4 do 13,5 K, pakiet nominalny i 100 losowych:

| Regulator | Pulsacja odcięcia, ρ = 9 K | Zapas opóźnienia, ρ = 9 K | Najgorszy zapas opóźnienia | Najgorszy szczyt wrażliwości |
|---|---:|---:|---:|---:|
| PI | 1,09 mrad/s | 1674 s | 803 s | 1,04 |
| GS | 2,38 mrad/s | 713 s | 588 s | 1,05 |
| LQI | 15,1 mrad/s | 85 s | 51 s | 1,12 |
| H∞ | 66,0 mrad/s | 28 s | 12 s | 1,00 |

![Synteza regulatorów](../figures/e24_synteza.png)

**Wnioski.**

- Sprzężenie w przód zmniejsza RMS uchybu ponad dwukrotnie bez częstszych zmian sterowania. To najtańsza poprawa regulatora z wykładu.
- LQI, H∞, SMC i MRAC utrzymują rdzeń w granicach 0,65 K. Ceną jest zmienność sterowania od 17 do 95 razy większa niż w GS-FF, głównie z powodu szumu czujnika.
- Odporność na parametry nie oznacza odporności na opóźnienie. H∞ ma gwarancję dla niepewnego wzmocnienia, ale najgorszy zapas opóźnienia wynosi 12 s, czyli mniej niż stała czasowa napędu. Napęd inercyjny przesuwa fazę mniej niż czyste opóźnienie i w próbie układ pozostał stabilny. Czyste opóźnienie 15 s w obiegu cieczy mogłoby go zdestabilizować.
- MRAC po awarii ma uchyb 0,13 K zamiast 0,20 K w LQI i podaje sprawność chłodzenia 60%, zgodną z prawdą. Przy utracie 70% sprawności uchyb po skoku strat wynosi 0,31 K, a w LQI 0,50 K.
- Zbyt szybka adaptacja szkodzi. Dwunastokrotnie większe Γ wywołuje trwałe drgania estymaty.
- SMC ma najmniejszy uchyb przed awarią, ale po niej zostaje stałe 0,2 K, bo nie ma całkowania.
- Przy utracie 80% chłodzenia wszystkie regulatory się nasycają. LQI, H∞, SMC i MRAC mają wtedy ten sam uchyb, około 1,8 K. Decyduje moc chłodzenia, a nie prawo sterowania.

**Szybkie ładowanie.** Dla strat z sesji LIFE przy 25°C T_c,max wynosi 35,9°C (PI), 35,2°C (GS), 32,1°C (GS-FF), 31,3°C (LQI), 31,2°C (H∞ i MRAC) i 30,0°C (SMC). Przy 35°C LQI, H∞, SMC i MRAC mają 35,2°C, a GS-FF 35,4°C, bo rdzeń startuje z 35°C. GS-FF w strategii LIFE traci więc do metod optymalnych najwyżej 1 K, a do SMC 2 K. Zysk w temperaturze nie zmienia oceny wymagania T_c < 40°C. W projekcie pozostaje GS-FF: ma duży zapas opóźnienia pętli GS i oszczędza napęd. Regulator SMC z diagnostyką RLS działa po awarii (E15).

**Simulink.** Model `simulink/btms_regulatory.slx` zawiera przebieg próby, cztery podsystemy regulatorów, napęd, pakiet i obserwator ze standardowych bloków, bez MATLAB Function. Regulator wybiera Multiport Switch. Polecenie `bench_blocks_params('MRAC', 0.6)` ustawia regulator i sprawność po awarii. Model całkuje w czasie ciągłym (ode45), a decyzje o nasyceniu podejmuje co 1 s, jak sterownik cyfrowy. `run_bench_blocks` porównuje go ze skryptem bez szumu: największa różnica T_c wynosi 0,009 K, a estymaty sprawności 0,8 p.p.

![Stanowisko w Simulinku](../figures/e24_simulink_bloki.png)

![Podsystem MRAC](../figures/e24_simulink_mrac.png)

![Podsystem LQI i H∞](../figures/e24_simulink_lqi.png)

![Zgodność bloków i skryptu](../figures/e24_simulink_zgodnosc.png)

### E25. Pętla SOH przez 10 lat w Simulinku ze standardowych bloków

Model `simulink/btms_10_lat.slx` buduje skrypt `build_soh_blocks.m`. Zawiera najwolniejszą pętlę projektu: starzenie baterii, pomiar pojemności, estymator RLS i regulator PI poziomu ochrony. Jest to model dyskretny z krokiem jednego miesiąca, 120 kroków na 10 lat. Składa się z 232 standardowych bloków, bez MATLAB Function i S-Function.

| Podsystem | Bloki | Równanie |
|---|---|---|
| Kalendarz | Digital Clock, Math Function mod, Bias | czas t [lata] i numer miesiąca |
| Obciążenie miesiąca | n-D Lookup Table | dni i cykle zastępcze, litowanie, energia i T_c,max w funkcji miesiąca, λ i SOH |
| Starzenie | Unit Delay, Sum, Math Function pow, Gain | Q = k_cal S_cal^0,75 + k_cyc S_cyc^0,5 + Q_pl, SOH = 1 − Q |
| Pomiar pojemności | From Workspace, Sum, Gain | SOH_m = SOH (1 + b) + szum 0,5 p.p. |
| Estymator RLS | Matrix Multiply, Dot Product, Unit Delay, Transpose | K = Rφ/(μ + φᵀRφ), θ ← θ + K (SOH_m − φᵀθ), R ← (R − KφᵀR)/μ |
| Regulator PI poziomu ochrony | Gain, Unit Delay, Compare To Constant, Logical Operator, Saturation | λ = sat(λ₀ + K_p e + K_i Σe), sumowanie zatrzymane w nasyceniu |
| Parametry ładowania | Gain, Bias | docelowy SOC, prąd DC i progi chłodzenia z λ |
| Ocena wymagań | Unit Delay, MinMax, Logical Operator | SOH na końcu, lata z SOH ≥ 80%, T_c,max, energia, wskaźnik spełnienia |

Tablice obciążenia liczy `soh_load_tables.m` tą samą funkcją `simulate_day`, której używa skrypt, i zapisuje w `data/soh_tables.mat`. Model sprawdza więc niezależnie starzenie, estymator i regulator, a nie przebieg pojedynczej doby. Sesję ładowania sprawdza E22. Siatka SOH dla strategii STD i LIFE ma krok 2 p.p., bo litowanie zimą zależy od SOH progowo. Rzadsza siatka dawała w Opolu błąd 0,47 p.p.

| Klimat | Strategia | SOH po 10 latach: bloki i skrypt | Największa różnica SOH | T_c,max: bloki i skrypt | Energia: bloki i skrypt |
|---|---|---:|---:|---:|---:|
| Opole | STD-90 | 87,33 i 87,33% | 0,04 p.p. | 35,0 i 35,0°C | 1,6 i 1,6 kWh/rok |
| Opole | LIFE-ADAPT i LIFE-PRO | 89,08 i 89,09% | 0,01 p.p. | 32,5 i 32,5°C | 19,1 i 19,0 kWh/rok |
| Madryt | STD-90 | 83,42 i 83,44% | 0,02 p.p. | 35,3 i 35,4°C | 3,3 i 3,3 kWh/rok |
| Madryt | LIFE-ADAPT i LIFE-PRO | 85,56 i 85,57% | 0,01 p.p. | 32,7 i 32,7°C | 16,1 i 15,9 kWh/rok |
| Dubaj | STD-90 | 68,83 i 68,82% | 0,03 p.p. | 41,6 i 41,6°C | 30,8 i 30,9 kWh/rok |
| Dubaj | LIFE-ADAPT | 80,50 i 80,50% | 0,04 p.p. | 41,5 i 41,5°C | 418 i 417 kWh/rok |
| Dubaj | LIFE-PRO | 81,51 i 81,52% | 0,04 p.p. | 33,0 i 33,0°C | 460 i 458 kWh/rok |

Poziom ochrony λ różni się od skryptu najwyżej o 0,03.

**Odporność.** Symulacja 10 lat trwa w tym modelu ułamek sekundy, dlatego można szybko sprawdzić, co się dzieje, gdy bateria starzeje się inaczej niż model, a sterownik o tym nie wie. Wyniki dla Dubaju:

| Starzenie względem modelu | STD-90 | LIFE | LIFE-ADAPT | LIFE-PRO |
|---:|---:|---:|---:|---:|
| 70% | 78,1% | 83,5% | 82,0% | 82,9% |
| 80% | 75,0% | 81,1% | 82,5% | 82,3% |
| 90% | 71,9% | 78,8% | 82,0% | 82,6% |
| 100% | 68,8% | 76,4% | 80,5% | 81,5% |
| 110% | 65,8% | 74,1% | 78,8% | 80,0% |
| 120% | 62,7% | 71,8% | 76,9% | 78,3% |
| 130% | 59,7% | 69,4% | 75,4% | 76,7% |

- Rozrzut wyniku maleje z 18,4 p.p. (STD-90) i 14,1 p.p. (LIFE) do 7,1 p.p. (LIFE-ADAPT) i 6,3 p.p. (LIFE-PRO). To skutek sprzężenia od zmierzonego SOH.
- Gdy bateria starzeje się wolniej, pętla łagodzi ochronę i wynik wraca w okolice celu 82%. Dlatego przy 70% strategia LIFE ma więcej SOH niż LIFE-PRO.
- Przy starzeniu szybszym o 10% LIFE-PRO osiąga 79,96%, czyli granicę wymagania. Przy 20% wymaganie nie jest już spełnione, bo λ jest już na górnej granicy i regulator nie ma więcej do dyspozycji.
- Czujnik prądu zawyżający o 2% obniża SOH LIFE-ADAPT do 79,6%, tak samo jak w E16. LIFE-PRO ma wtedy 80,3%, a przy 3% spada do 79,3%.

Inną sytuację ustawia `soh_blocks_params(strategia, klimat, mnożnik_starzenia, błąd_czujnika)`, na przykład `soh_blocks_params('LIFE_PRO', 'dubaj', 1.2)`. Porównanie i wykresy liczy `run_soh_blocks`.

![Model pętli SOH](../figures/e25_simulink_bloki.png)

![Podsystem estymatora RLS](../figures/e25_simulink_rls.png)

![Podsystem regulatora PI](../figures/e25_simulink_pi.png)

![Podsystem starzenia](../figures/e25_simulink_starzenie.png)

![Zgodność i odporność](../figures/e25_petla_soh.png)

### E26. Estymacja SOC filtrem Kalmana

E26 porównuje całkowanie prądu (CC), klasyczny EKF i filtr EKF-AR z punktu 4.6. Każdy przypadek to 45 min jazdy miejskiej z odzyskiem energii, 10 min postoju i szybkie ładowanie do 80%.

W 100 losowych przypadkach zmieniają się: błąd początkowy SOC do ±20 p.p., przesunięcie czujnika prądu do ±2 A, błąd jego wzmocnienia do ±1%, rezystancja od 80 do 130% modelu, błąd OCV do ±5 mV i otoczenie od 0 do 30°C. Co setna próbka napięcia jest odstająca o 50 mV. Wskaźniki liczone są po pierwszych 10 minutach.

| Estymator | RMSE średni | RMSE najgorszy | Największy błąd, średnio | Największy błąd, najgorszy przypadek |
|---|---:|---:|---:|---:|
| całkowanie prądu (CC) | 9,02 p.p. | 19,63 p.p. | 9,33 p.p. | 20,13 p.p. |
| EKF | 0,70 p.p. | 1,90 p.p. | 1,11 p.p. | 2,57 p.p. |
| **EKF-AR** | **0,34 p.p.** | **0,72 p.p.** | **0,45 p.p.** | **1,14 p.p.** |

Filtr EKF-AR podaje też parametry, których klasyczny filtr nie zna: mnożnik rezystancji z błędem RMS 1,2% (najgorszy 3,2%) i przesunięcie czujnika prądu z błędem RMS 0,14 A (najgorszy 0,31 A). Z pierwszego korzysta adaptacyjny limit anody.

![Estymacja SOC](../figures/e26_estymacja_soc.png)

**Pomiary NASA B0005.** Filtr sprawdzono na 166 rozładowaniach rzeczywistego ogniwa (`nasa_soc_validation.m`). Charakterystyka OCV i parametry R0, R1 i τ pochodzą z jednego cyklu, a pozostałe rozładowania służą tylko do sprawdzenia. SOC odniesienia to całka prądu względem pojemności zmierzonej w danym rozładowaniu. Estymator zna pojemność z poprzedniego rozładowania i startuje z SOC zaniżonym o 20 p.p.

| Estymator | RMSE średni | RMSE mediana | RMSE najgorszy |
|---|---:|---:|---:|
| całkowanie prądu (CC) | 19,7 p.p. | 19,6 p.p. | 22,9 p.p. |
| EKF | 3,8 p.p. | 2,8 p.p. | 9,8 p.p. |
| **EKF-AR** | **1,7 p.p.** | **1,8 p.p.** | **3,8 p.p.** |

Błąd na pomiarach jest większy niż w symulacji, bo model 1RC nie opisuje dokładnie końca rozładowania, a charakterystyka OCV pochodzi z prądu 1,5 do 2 A, a nie z pomiaru quasi-statycznego. Przewaga EKF-AR rośnie z wiekiem ogniwa, bo estymuje on wzrost rezystancji. Dopasowany wzrost wynosi 1,27 na jednostkę utraty pojemności, a model projektu przyjmuje γ_R = 2,5. Dla tego ogniwa model projektu jest więc ostrożny.

![Estymacja SOC na danych NASA](../figures/e26_nasa_soc.png)

**Model Simulink ze standardowych bloków.** Model `simulink/btms_estymator.slx` buduje skrypt `build_ekf_blocks.m`. Zawiera ogniwo 1RC, czujniki, filtr EKF-AR i ocenę estymaty: 308 bloków, bez MATLAB Function i S-Function. Równania filtru są złożone z bloków Matrix Multiply, Product, Transpose, Unit Delay, MinMax i Lookup Table. Model dyskretny liczy z krokiem 1 s.

| Podsystem | Równanie |
|---|---|
| Ogniwo 1RC | SOC i V₁ z prądu, napięcie z rezystancją pomnożoną przez wartość rzeczywistą |
| Czujniki BMS | przesunięcie i wzmocnienie prądu, szum, próbki odstające |
| Filtr: innowacja i wzmocnienie | ν = U_m − Û, S = HCHᵀ + R w², K = CHᵀ/S |
| Filtr: korekta | x̂ + Kν z ograniczeniem SOC i r, postać Josepha |
| Filtr: adaptacja R | filtr mocy innowacji i R = max(R_nom, Ĉ − HCHᵀ) |
| Filtr: predykcja | x⁺ = f(x̂, I), C⁺ = FCFᵀ + Q Δt |

`run_ekf_blocks` porównuje model ze skryptem w czterech przypadkach. Największa różnica SOC wynosi 1,3·10⁻¹³ p.p., a mnożnika rezystancji 1,1·10⁻¹⁴, czyli tyle, ile wynoszą zaokrąglenia. Inny przypadek ustawia `ekf_blocks_params(mnożnik_rezystancji, przesunięcie_A, błąd_SOC, otoczenie)`.

![Model estymatora](../figures/e26_simulink_bloki.png)

![Podsystem filtru Kalmana](../figures/e26_simulink_filtr.png)

![Podsystem wzmocnienia](../figures/e26_simulink_wzmocnienie.png)

![Podsystem predykcji](../figures/e26_simulink_predykcja.png)

![Zgodność bloków i skryptu](../figures/e26_simulink_zgodnosc.png)

### E27. Sterowanie predykcyjne szybkim ładowaniem

Strategia LIFE składa się z prostych limitów. E27 sprawdza, ile traci ona względem regulatora MPC z punktu 4.8, który optymalizuje prąd i temperaturę w ruchomym horyzoncie. Auto jest podłączone zimne, bez podgrzewania w drodze, SOC rośnie od 20 do 80%.

| Otoczenie | 300 A, LIFE: czas, energia, utrata | 300 A, MPC | 500 A, LIFE | 500 A, MPC |
|---:|---:|---:|---:|---:|
| −20°C | 38,8 min, 2,45 kWh, 61 ppm | 39,0 min, 2,43 kWh, 57 ppm | 34,1 min, 2,58 kWh, 152 ppm | 34,0 min, 2,74 kWh, 167 ppm |
| −10°C | 31,7 min, 1,73 kWh, 67 ppm | 32,0 min, 1,70 kWh, 62 ppm | 26,6 min, 1,87 kWh, 169 ppm | 26,5 min, 2,02 kWh, 182 ppm |
| 0°C | 25,7 min, 1,10 kWh, 75 ppm | 26,0 min, 1,04 kWh, 70 ppm | 20,1 min, 1,24 kWh, 197 ppm | 20,0 min, 1,39 kWh, 208 ppm |
| 10°C | 21,9 min, 0,61 kWh, 88 ppm | 22,0 min, 0,52 kWh, 80 ppm | 15,6 min, 0,77 kWh, 232 ppm | 15,5 min, 0,88 kWh, 239 ppm |
| 25°C | 21,0 min, 0,42 kWh, 113 ppm | 21,0 min, 0,46 kWh, 100 ppm | 13,7 min, 0,59 kWh, 291 ppm | 14,0 min, 0,60 kWh, 287 ppm |
| 35°C | 21,0 min, 0,70 kWh, 129 ppm | 21,0 min, 0,72 kWh, 121 ppm | 14,9 min, 0,72 kWh, 293 ppm | 15,0 min, 0,72 kWh, 287 ppm |

STD-90 podłączony zimny nie kończy ładowania w 120 min przy −10 i −20°C, bo nie podgrzewa pakietu.

- Czasy LIFE i MPC różnią się najwyżej o 0,3 min. Limit potencjału anody jest więc prawie optymalny. Podobny wniosek dla modelu elektrochemicznego podają Li i in. (2021): regulator PI przełączany ograniczeniami dorównuje nieliniowemu MPC przy dużo mniejszym koszcie obliczeń.
- MPC dla stacji 300 A zmniejsza utratę pojemności o 4 do 13 ppm na sesję przy tym samym czasie, głównie dzięki łagodniejszemu grzaniu.
- Horyzont musi objąć zysk z podgrzania. Przy −20°C horyzont do 2,5 min nie widzi tego zysku, regulator nie grzeje i ładowanie nie kończy się w 120 min. Horyzont 5 min daje 46 min, a od 10 min wynik wynosi 39 min. Przy −10°C odpowiednio 62,5 min dla 2,5 min i 32 min od 10 min.
- Waga energii zamienia czas na energię. Przy −10°C w_E = 1 min/kWh skraca zużycie z 1,70 do 1,34 kWh za cenę 1 min, a w_E = 3 do 0,95 kWh za cenę 12,5 min.
- Sesja wymaga od 35 do 85 zadań kwadratowych. Każde, razem z linearyzacją modelu, trwa w MATLAB-ie około 20 ms, a reszta warunków KKT nie przekracza 10⁻⁷. Obliczenia mieszczą się więc w okresie 30 s z dużym zapasem.

W projekcie pozostaje LIFE jako strategia podstawowa. MPC potwierdza jej nastawy i daje projektantowi pokrętło między czasem, energią i trwałością.

![Sterowanie predykcyjne](../figures/e27_mpc.png)

### E28. Odporny i adaptacyjny limit anody

E28 sprawdza limity z punktu 4.7, gdy regulator nie zna rezystancji pakietu. W 200 losowych sesjach rezystancja całego ogniwa różni się od modelu o −20 do +30%, rezystancja anody dodatkowo o ±10%, otoczenie ma od −15 do 15°C, a połowa sesji zaczyna się bez podgrzewania w drodze. Czujnik prądu ma przesunięcie do ±2 A i błąd wzmocnienia do ±1%, a SOC błąd początkowy do ±5 p.p. Wszystkie strategie korzystają z SOC z filtru EKF-AR. Wzorzec to LIFE, która zna prawdziwe parametry i stan.

| Limit | Sesje z φ_an < 0 V | Najmniejszy potencjał anody | Litowanie: średnio i najgorszy przypadek | Mediana czasu | Średnia utrata w sesji |
|---|---:|---:|---:|---:|---:|
| STD-90 | 34,5% | −44,4 mV | 128 i 1677 ppm | 54,1 min | 158 ppm |
| LIFE | 28,5% | −54,3 mV | 61 i 1198 ppm | 21,9 min | 153 ppm |
| LIFE-ROB | 0,0% | 10,0 mV | 0 i 0 ppm | 23,1 min | 91 ppm |
| LIFE-ADR | 0,0% | 14,9 mV | 0 i 0 ppm | 22,4 min | 92 ppm |
| MPC-ADR | 0,0% | 14,9 mV | 0 i 0 ppm | 23,0 min | 86 ppm |
| wzorzec | 0,0% | 9,8 mV | 0 i 0 ppm | 21,9 min | 92 ppm |

- Limit nominalny LIFE zawodzi w 28,5% sesji. Zapas 15 mV wystarcza tylko do błędu rezystancji od 10 do 17%, zgodnie ze wzorem z punktu 4.7.
- LIFE-ROB i LIFE-ADR nie dopuszczają do litowania w żadnej sesji. Średnia utrata pojemności spada ze 153 do około 92 ppm, czyli do poziomu wzorca.
- Zapas na najgorszy przypadek kosztuje względem wzorca średnio 1,6 min, a adaptacja 0,6 min. Adaptacja nie karze baterii, której rezystancja jest mniejsza od przyjętej.
- MPC-ADR także nie dopuszcza do litowania i ma najmniejszą utratę pojemności, 86 ppm. Ładuje o około 0,5 min dłużej niż LIFE-ADR, bo jego koszt uwzględnia energię i starzenie.
- Estymata rezystancji na końcu sesji ma błąd RMS 1,5%, a największy 3,0%.

LIFE-ADR nie jest lepszy w każdej sesji. Przy rezystancji większej o 30% i −5°C ładuje 32,0 min, a LIFE-ROB 31,6 min, bo na początku sesji estymata jest niepewna. Zysk adaptacji pojawia się w bateriach z rezystancją bliską modelowi albo mniejszą.

![Odporny i adaptacyjny limit anody](../figures/e28_limit_anody.png)

### Testy poprawności (`run_tests`)

| test | wynik | wartość |
|---|---|---|
| T1 bilans energii, reszta w kroku poniżej 10⁻⁶ J | OK | 1,69·10⁻⁹ J |
| T2 bilans ładunku, całka prądu równa zmianie SOC | OK | 9,88·10⁻¹⁵ |
| T3 zbieżność względem kroku, różnica Tc,max poniżej 0,05 K | OK | 0,000 K |
| T4 stabilność przy kroku 600 s, monotoniczne stygnięcie | OK | T_end = 10,000 °C |
| T5 faza CV, napięcie ogniwa nie przekracza 4,202 V | OK | U_max = 4,2000 V |
| T6 strategia LIFE, potencjał anody nieujemny od -10 do 25°C | OK | phi_min = 11,2 mV |
| T7 harmonogram GS, k(17 K) = 1 i k(2 K) = 3 | OK |  |
| T8 obserwator, błąd estymacji Tc poniżej 0,1 K po 10 min | OK | 0,0841 K |
| T9 starzenie rośnie z temperaturą, SOC i prądem | OK | utrata pojemności: 35°C 2,14, SOC 90% 1,57, 2C 1,42 raza |
| T10 kalibracja, starzenie kalendarzowe 9% po 10 latach w 25°C | OK | 0,0900 |
| T11 powtarzalność, to samo ziarno daje ten sam wynik | OK | SOH(1 rok) = 0,96466 |
| T12 pakiet 96s50p, 175 Ah, 60,48 kWh, 53,76 mOhm | OK |  |
| T13 złożenie mechanizmów daje strategię LIFE | OK | SOH(1 rok) = 0,96546 |
| T14 LIFE-PRO w Dubaju, rdzeń w pracy poniżej 40°C | OK | Tc,max = 33,0 °C |
| T15 energia chłodzenia postojowego pobrana z baterii | OK | różnica mocy 0,0% |
| T16 RLS, sprawność chłodzenia po awarii z błędem poniżej 0,05 | OK | estymata 0,380, prawda 0,400 |
| T17 awaria 90% chłodzenia, ADAPT utrzymuje rdzeń do 36,5°C | OK | Tc,max = 35,9 °C |
| T18 bez awarii brak alarmu i ten sam czas ładowania | OK | 22,7 min |
| T19 starzenie kalendarzowe proporcjonalne do Schmalstiega | OK | stosunek 0,623, rozrzut 8,4·10⁻⁵ |
| T20 pomiar pojemności nieobciążony, błąd prądu 2% daje 2% SOH | OK | 0,9013 i 0,9194 |
| T21 moduły, odchyłki o średniej zero i rozpiętości 3/4 przyrostu cieczy | OK | 1,875 K |
| T22 4 moduły bez gradientu równe modelowi skupionemu | OK | różnica SOH 1,3·10⁻¹³ |
| T23 rewersja przepływu co 120 s zmniejsza różnicę temperatur modułów | OK | 2,50 K i 0,76 K |
| T24 metoda wieloskalowa, różnica SOH po roku poniżej 0,2 p.p. | OK | 0,059 p.p. |
| T25 klimat z norm 1991-2020 w środkach miesięcy, sinusoida bez zmian | OK | 0 K |
| T26 gain scheduling, ta sama pulsacja odcięcia dla ρ 6, 10 i 17 K | OK | rozrzut 0 |
| T27 tablice starzenia w btms_bloki, błąd interpolacji poniżej 0,5% (200 punktów) | OK | błąd względny 3,3·10⁻³ |
| T28 front Pareto: punkty niezdominowane 1, 2 i 3 | OK | [1 1 1 0 0 0] |
| T29 próba stanowiskowa zgodna z pack_step, awaria chłodzenia w połowie | OK | 2,3·10⁻¹⁰ K |
| T30 LQI: rozwiązanie DARE i stabilna pętla | OK | reszta 9,8·10⁻¹³, największy biegun 0,9922 |
| T31 H∞: norma pętli do γ = 1, wzmocnienie ±67% i G_cs ±20% | OK | norma 0,986 |
| T32 MRAC: P > 0, pochodna V ujemna, estymata sprawności 100% i 60% | OK | 1,000 i 0,600 |
| T33 modele z bloczków bez MATLAB Function i S-Function | OK | 1186 bloków, funkcji 0 |
| T34 tablice pętli SOH zgodne z modelem doby i parametrami P | OK | 0 |
| T35 EKF-AR: RMSE SOC do 0,5 p.p., rezystancja do 2%, przesunięcie do 0,4 A | OK | 0,03 p.p., 0,007, 0,10 A |
| T36 EKF-AR: błąd SOC w granicach 3σ przez co najmniej 99% czasu | OK | 100,0% |
| T37 solver QP: rozwiązanie znane analitycznie i reszta KKT losowych zadań | OK | 4,8·10⁻⁷ i 9,3·10⁻⁸ |
| T38 MPC w −10°C: anoda, temperatura, czas względem LIFE | OK | 32,0 i 31,7 min |
| T39 rezystancja +30%: LIFE poniżej 0 V, LIFE-ROB i LIFE-ADR powyżej | OK | −28,4, 25,2 i 27,1 mV |
| T40 pomiary NASA B0005: EKF-AR dokładniejszy niż EKF i całkowanie prądu | OK | 19,7, 3,8 i 1,7 p.p. |

---

## 8. Spełnienie wymagań

| # | Wymaganie | Wynik | Dowód |
|---|---|---|---|
| 1 | SOH ≥ 80% po 10 latach | LIFE-PRO: 89,1% (Opole), 85,6% (Madryt), 81,5% (Dubaj). Typowy BMS nie spełnia w Dubaju (64,4% i 68,8%), a STD-100 także w Madrycie (79,9%) | E05, E13 |
| 1a | odporność wymagania 1 | 98% losowych pakietów z LIFE-ADAPT i 76% z STD-90 (Madryt). W analizie wrażliwości LIFE-ADAPT nie spada poniżej 82,5% | E06, E14 |
| 2 | utrzymanie pojemności | brak litowania w strategiach LIFE we wszystkich klimatach. W Dubaju strata kalendarzowa spada z 22,2 do 10,7 p.p., a czas do 80% SOH rośnie z 4,1 do 11,6 roku | E05, E13 |
| 3 | sterowanie parametrami ładowania | prąd z limitu potencjału anody, CC-CV do 4,20 V, limit DC od 300 do 165 A, docelowy SOC od 65 do 85%, ładowanie kończone przed wyjazdem, podgrzewanie przed szybkim ładowaniem. Przy 0°C ładowanie od 20 do 80% trwa 21,7 min zamiast 46,7 min | E02, E04, E05 |
| 4 | nominalne temperatury | szybkie ładowanie LIFE: T_c,max ≤ 32,4°C przy otoczeniu od −10 do 40°C. LIFE-PRO: rdzeń w pracy do 33,0°C przez 10 lat we wszystkich klimatach. Potencjał anody nieujemny (T6). Po awarii chłodzenia układ adaptacyjny utrzymuje rdzeń do 36,2°C | E02, E05, E11, E15 |

Wszystkie cztery wymagania we wszystkich trzech klimatach spełnia tylko **LIFE-PRO**. LIFE-ADAPT ma w Dubaju 80,5% SOH, ale po postoju bez ładowarki rdzeń osiąga 41,5°C w 30 ze 120 miesięcy. Tabelę dla wszystkich strategii generuje `run_all` w `results/PODSUMOWANIE.md` z pliku `e05_lifetime_summary.csv`.

Granice wyniku: czujnik prądu zawyżający o 2% obniża SOH LIFE-ADAPT w Dubaju do 79,6% (E16). Przy starzeniu kalendarzowym jak w źródle LIFE-PRO osiąga w Dubaju 75,9% (E17).

| Metoda sterowania adaptacyjnego i odpornego | Zastosowanie | Wynik |
|---|---|---|
| gain scheduling | regulator chłodzenia GS-PI, k = 17/ρ | stała pulsacja odcięcia 2,61 mrad/s dla ρ ≥ 5,7 K (E03) |
| obserwator stanu | temperatura rdzenia z pomiaru powierzchni | błąd poniżej 0,1 K po 10 min (T8) |
| identyfikacja RLS z zapominaniem | parametry ECM, trend SOH, sprawność chłodzenia | R0 po skoku 23,17 mΩ przy prawdzie 23,29 mΩ (E07), sprawność 0,38 przy prawdzie 0,40 (T16) |
| adaptacja nadrzędna PI z anti-windupem | pętla SOH ustawia poziom ochrony λ | λ = 0 w Opolu i Madrycie, λ powyżej 0,95 w Dubaju od 3. roku (E05) |
| stabilność odporna | wspólna funkcja Lapunowa dla 952 wariantów | gwarantowany zanik 1,41·10⁻⁴ 1/s dla PI i 1,05·10⁻⁴ 1/s dla GS (E10) |
| sterowanie ślizgowe | chłodzenie po awarii | najwyższa T_c,max 39,5°C w 200 awariach (E15) |
| sterowanie optymalne LQI | chłodzenie, równanie Riccatiego i całkowanie uchybu | największy uchyb po skoku strat 0,62 K zamiast 3,85 K z PI (E24) |
| sterowanie odporne H∞ | chłodzenie, niepewność wzmocnienia ±67% i G_cs ±20% | γ_min = 0,876, uchyb po awarii 40% chłodzenia 0,09 K (E24) |
| adaptacja według modelu odniesienia (MRAC) | chłodzenie, prawo adaptacji z funkcji Lapunowa | estymata sprawności po awarii 60%, uchyb 0,13 K zamiast 0,20 K z LQI (E24) |
| estymacja stanu i parametrów | filtr Kalmana EKF-AR: SOC, przesunięcie czujnika prądu, rezystancja | RMSE SOC 0,34 p.p. w 100 losowych przypadkach, 1,7 p.p. na pomiarach NASA (E26) |
| sterowanie predykcyjne | nieliniowe MPC prądu i temperatury z własnym solverem QP | czas jak LIFE do 0,3 min, energia i utrata pojemności z wag kosztu (E27) |
| odporny i adaptacyjny limit prądu | potencjał anody przy nieznanej rezystancji | litowanie w 28,5% sesji z limitem nominalnym, w żadnej z LIFE-ROB, LIFE-ADR i MPC-ADR (E28) |
| analiza niepewności | Monte Carlo, wrażliwość, błędny model starzenia | E06, E14, E16, E17, E25 |
| weryfikacja modelu | pakiet z modułów, symulacja każdego dnia, normy klimatyczne | błąd modelu skupionego do 0,2 p.p. (E18), metody wieloskalowej do 0,09 p.p. (E19), modelu klimatu do 0,46 p.p. (E20) |
| dwie implementacje | Simulink ze standardowych bloków i skrypt MATLAB | sesja z dojazdem: czas ładowania do 0,03 min, T_c,max do 0,01 K, utrata pojemności do 0,1 ppm (E22), siedem regulatorów chłodzenia: T_c do 0,01 K (E24), pętla SOH przez 10 lat: SOH do 0,04 p.p. (E25), filtr Kalmana: SOC do 10⁻¹² p.p. (E26) |
| optymalizacja wielokryterialna | front Pareto czasu ładowania i utraty pojemności, 144 nastawy | nastawy z frontu: +0,22 do +0,59 p.p. SOH po 10 latach (E23) |
| porównanie z praktyką | czas szybkiego ładowania samochodów seryjnych | 24,5 min od 10 do 80% przy 25°C, samochody od 24 do 34 min (E21) |

## 9. Ograniczenia

- Współczynniki starzenia pochodzą z literatury, a nie z badań tego ogniwa. Wartości bezwzględne SOH wymagają kalibracji. Porównanie strategii jest wiarygodniejsze niż pojedyncze liczby.
- Pakiet modelujemy jako jedno „średnie” ogniwo. Gradient temperatury wzdłuż obiegu cieczy i rozrzut pojemności modułów bada E18. Model pomija gradient wewnątrz modułu i rozrzut rezystancji ogniw.
- Litowanie opisuje model progowy (potencjał anody z ECM), a nie elektrochemiczny model P2D.
- Przy ładowaniu energię układu termicznego pokrywa ładowarka i nie obciąża ona SOC. W jeździe i przy chłodzeniu postojowym LIFE-PRO pobiera ją bateria.
- Klimat to sinusoida albo średnie miesięczne z norm 1991–2020: bez pogody, nasłonecznienia i parkowania w garażu. Zamiana sinusoidy na normy zmienia SOH o najwyżej 0,46 p.p. (E20). Każdy miesiąc reprezentują dwa typowe dni: roboczy i w trasie. Symulacja każdego dnia zmienia wynik o mniej niż 0,1 p.p. (E19).
- Pętla SOH w E05 do E15 dostaje pomiar pojemności jako wartość prawdziwą z szumem 0,5 p.p. Pomiar z ładunku i OCV, wraz z błędem czujnika prądu, bada E16. Model pomiaru pomija histerezę OCV i niepełną relaksację napięcia po postoju.
- E24 porównuje same regulatory chłodzenia przy znanych stratach cieplnych i stałym otoczeniu. Nie liczy zużycia napędu ani energii. Gwarancja H∞ dotyczy sprzężenia od stanu, a dowód MRAC układu bez nasycenia i szumu.
- Obciążenie miesiąca w modelu E25 pochodzi z tablic policzonych skryptem doby. Zmiana parametrów pakietu wymaga ponownego policzenia tablic, co `soh_load_tables` robi samo.
- W E01 do E25 regulator zna SOC. Pracę ze SOC z filtru i błędami czujników sprawdzają E26 i E28. Filtr zna pojemność z pętli SOH i charakterystykę OCV z dokładnością do 5 mV. Histerezy OCV nie modelujemy.
- LIFE-ADR zakłada, że rezystancja anody zmienia się razem z rezystancją ogniwa z odchyłką do 10%. Bez elektrody odniesienia nie da się tego sprawdzić w pojeździe.
- MPC w E27 zna parametry pakietu. Porównanie dotyczy więc struktury regulatora, a nie odporności. Wariant z nieznaną rezystancją (MPC-ADR) bada E28.
- Poziom starzenia kalendarzowego wynosi 0,62 wartości modelu Schmalstiega i in. (2014). Przy starzeniu jak w źródle cel 80% w Dubaju nie jest osiągalny żadną z badanych strategii (E17).

---

## 10. Struktura kodu

```
Projekt/
├── start_here.m              menu
├── run_all.m                 testy, E01–E28, macierz wymagań, results/PODSUMOWANIE.md
├── URUCHOM.bat               otwiera MATLAB i przewodnik
├── przewodnik.m              cały projekt krok po kroku
├── panel.m                   BTMS Studio, interaktywna aplikacja (dodatek)
├── bms_setup.m               ścieżki
├── config/   bms_params.m, bms_derive.m      parametry ([W]/[L]/[Z])
├── model/    pack_step.m                     ECM 1RC + termika (niejawny Euler)
│             ocv_nmc.m, anode_ocp.m, cell_resistance.m
│             anode_plating.m, module_offsets.m  litowanie, temperatury modułów
│             aging_stress.m, aging_update.m, aging_init.m
├── control/  gs_gains.m, thermal_controller.m, core_observer.m
│             smc_controller.m, cooling_diagnosis.m, current_governor.m
│             charge_controller.m             warstwowy limit prądu
│             strategy_config.m, apply_lambda.m
│             soh_supervisor.m, soh_reference.m   RLS + PI budżetu zdrowia
│             thermal_loop.m                  pętla chłodzenia zlinearyzowana, L(jω), skok zakłócenia
│             capacity_estimator.m            pomiar pojemności z ładunku i OCV
│             design_regulators.m             synteza LQI, H∞ i MRAC (E24)
│             riccati_dare.m, riccati_care.m, regulator_loop.m
│             soc_ekf_init.m, soc_ekf.m       filtr Kalmana EKF i EKF-AR (E26)
│             mpc_charging.m, qp_ipm.m        sterowanie predykcyjne i solver QP (E27)
├── sim/      bms_step.m                      krok układu zamkniętego
│             simulate_session.m, simulate_day.m, simulate_lifetime.m, simulate_fault.m
│             climate_profile.m, climate_mean.m, ambient_temp.m, init_state.m
│             bench_scenario.m, simulate_bench.m, bench_metrics.m   próba stanowiskowa (E24)
│             sensor_init.m, sensor_step.m, simulate_estimation.m   czujniki i estymacja (E26, E28)
├── experiments/ exp01 … exp08, exp10 … exp21, exp23, exp24, exp26 … exp28, nasa_soc_validation.m, make_overview.m, make_requirements.m, make_diagrams.m, perturb_params.m
├── lab/      lab1 do lab7, ćwiczenia laboratoryjne (opis: LABORATORIUM.md)
├── simulink/ build_btms_simulink.m, run_simulink_validation.m, btms_life_simulink.slx   E09, bloki MATLAB Function
│             build_btms_blocks.m, btms_blocks_params.m, run_simulink_blocks.m, btms_bloki.slx   E22, standardowe bloki
│             build_bench_blocks.m, bench_blocks_params.m, run_bench_blocks.m, btms_regulatory.slx   E24, standardowe bloki
│             build_soh_blocks.m, soh_load_tables.m, soh_blocks_params.m, run_soh_blocks.m, btms_10_lat.slx   E25, standardowe bloki
│             build_ekf_blocks.m, ekf_blocks_params.m, run_ekf_blocks.m, btms_estymator.slx   E26, standardowe bloki
│             open_model.m                    otwieranie schematów
│             private/                        wspólne narzędzia do budowy schematów
├── tests/    run_tests.m
├── utils/    lin_interp.m, pareto_front.m, plot_style.m, save_fig.m, save_csv.m, num_pl.m, tern.m
├── data/     B0005.mat (NASA), soh_tables.mat (tablice obciążenia do E25)
├── results/  *.csv, e05_lifetime.mat, PODSUMOWANIE.md
└── figures/  *.png
```

### Aplikacja BTMS Studio (`panel`)

Polecenie `panel` otwiera aplikację z dziesięcioma zakładkami. Każda zakładka liczy wyniki tymi samymi funkcjami co eksperymenty.

| Zakładka | Zawartość |
|---|---|
| Projekt | wymagania i ich spełnienie, tabela SOH z E05, schemat układu, uruchomienie testów |
| Szybkie ładowanie | sesja DC dla wybranych strategii, w tym MPC i limitów LIFE-ROB, LIFE-ADR, MPC-ADR, temperatury, SOC i wariantu pakietu. Lista „Rzeczywista bateria” zwiększa rezystancję pakietu o 30% bez wiedzy regulatora. Wskaźniki, przebiegi i cyfrowy bliźniak pakietu: rdzeń, powierzchnia, ciecz, SOC, prąd i potencjał anody. Suwak i przycisk „Odtwórz” przewijają sesję w czasie |
| Doba | 24 godziny użytkowania w wybranym klimacie, miesiącu i rodzaju dnia, klimat z sinusoidy albo z norm |
| 10 lat | eksploatacja z pętlą SOH: SOH, poziom ochrony λ, docelowy SOC, energia układu termicznego. Przebieg dzienny, liczba szybkich ładowań, horyzont i model klimatu do wyboru |
| Regulator GS | suwak punktu pracy ρ, moduł L(jω), odpowiedź na skok strat 1 kW, nastawy, pulsacja odcięcia i zapas fazy dla PI i GS |
| Metody sterowania | próba stanowiskowa z E24: wybór regulatorów, skala awarii, rzeczywisty pakiet, stała czasowa napędu, szum czujnika i szybkość adaptacji MRAC. Przebiegi, estymata sprawności chłodzenia i tabela wskaźników |
| Estymacja | jazda, postój i szybkie ładowanie z trzema estymatorami SOC. Pola błędu początkowego, przesunięcia i wzmocnienia czujnika prądu, rezystancji, błędu OCV i temperatury. Przebieg SOC, błąd, estymata rezystancji i przesunięcia, tabela błędów |
| Anoda | mapa bezpiecznego prądu w funkcji temperatury i SOC, potencjał anody w funkcji prądu, suwaki temperatury i SOC, wybór SOH |
| Simulink | wybór jednego z czterech modeli z bloczków, strategii albo regulatora i warunków. Przycisk „Uruchom symulację” liczy model i nakłada wynik skryptu, tabela porównuje oba. Podgląd schematów i otwarcie modelu w Simulinku |
| Wyniki | wszystkie wykresy z folderu `figures` z opisami |

---

## 11. Bibliografia

1. Schmalstieg J., Käbitz S., Ecker M., Sauer D. U., *A holistic aging model for Li(NiMnCo)O2 based 18650 lithium-ion batteries*, J. Power Sources 257 (2014) 325–334.
2. Waldmann T., Wilka M., Kasper M., Fleischhammer M., Wohlfahrt-Mehrens M., *Temperature dependent ageing mechanisms in Lithium-ion batteries – A Post-Mortem study*, J. Power Sources 262 (2014) 129–135.
3. Wang J. i in., *Cycle-life model for graphite-LiFePO4 cells*, J. Power Sources 196 (2011) 3942–3948.
4. Doyle M., Newman J., Gozdz A. S., Schmutz C. N., Tarascon J.-M., *Comparison of modeling predictions with experimental data from plastic lithium ion cells*, J. Electrochem. Soc. 143 (1996) 1890–1903.
5. Plett G. L., *Battery Management Systems*, tomy I–II, Artech House, 2015–2016.
6. Rugh W. J., Shamma J. S., *Research on gain scheduling*, Automatica 36(10) (2000) 1401–1425.
7. Åström K. J., Wittenmark B., *Adaptive Control*, 2nd ed., Addison-Wesley, 1995.
8. Saha B., Goebel K., *Battery Data Set*, NASA Ames Prognostics Data Repository, 2007.
9. Lin X. i in., *Online parameterization of lumped thermal dynamics in cylindrical lithium ion batteries*, IEEE Trans. Control Syst. Technol. 21(5) (2013).
10. Bhundiya H., Hunt M., Drolen B., *Effective radial thermal conductivities of 18650 and 26650 Li-ion cells*, TFAWS 2018.
11. Forgez C., Do D. V., Friedrich G., Morcrette M., Delacourt C., *Thermal modeling of a cylindrical LiFePO4/graphite lithium-ion battery*, J. Power Sources 195(9) (2010) 2961–2968.
12. Keil P., Schuster S. F., Wilhelm J., Travi J., Hauser A., Karl R. C., Jossen A., *Calendar aging of lithium-ion batteries. I. Impact of the graphite anode on capacity fade*, J. Electrochem. Soc. 163(9) (2016) A1872–A1880.
13. Su B., Ke X., Yuan C., *Electrochemical modeling of calendar capacity loss of nickel-manganese-cobalt (NMC)-graphite lithium ion batteries*, arXiv:2103.02166 (2021).
14. Geotab, *How long do electric car batteries last? What analyzing 10,000 EVs tells us*, geotab.com/blog/ev-battery-study, 2024, oraz *Updated analysis finds average battery degradation of 2.3% per year*, komunikat prasowy, styczeń 2026.
15. Mahamud R., Park C., *Reciprocating air flow for Li-ion battery thermal management to improve temperature uniformity*, J. Power Sources 196(13) (2011) 5685–5696.
16. IMGW-PIB, normy klimatyczne 1991–2020, stacja Opole. Wartości z tabeli *Climate data for Opole*, en.wikipedia.org/wiki/Opole, dostęp 24.12.2026.
17. AEMET, *Valores climatológicos normales 1991–2020*, stacja Madrid Retiro. Wartości z tabeli *Climate data for Madrid*, en.wikipedia.org/wiki/Madrid, dostęp 24.12.2026.
18. NOAA, *Climate normals 1991–2020*, Dubai International Airport. Wartości z tabeli *Climate data for Dubai*, en.wikipedia.org/wiki/Climate_of_Dubai, dostęp 24.12.2026.
19. EV Database, karty pojazdów MG4 Electric 64 kWh, CUPRA Born 150 kW 58 kWh, Tesla Model 3 RWD (2025): pojemność użytkowa, moc i czas ładowania od 10 do 80%, ev-database.org, dostęp 24.12.2026.
20. Członkowski, Herman, *Dyskretne sterowanie LQR*, prezentacja z przedmiotu Sterowanie adaptacyjne i odporne, Politechnika Opolska, 12.11.2026.
21. Anderson B. D. O., Moore J. B., *Optimal Control: Linear Quadratic Methods*, Prentice Hall, 1990.
22. Doyle J. C., Glover K., Khargonekar P. P., Francis B. A., *State-space solutions to standard H2 and H∞ control problems*, IEEE Trans. Autom. Control 34(8) (1989) 831–847.
23. Ioannou P. A., Sun J., *Robust Adaptive Control*, Prentice Hall, 1996.
24. Slotine J.-J. E., Li W., *Applied Nonlinear Control*, Prentice Hall, 1991.
25. Plett G. L., *Extended Kalman filtering for battery management systems of LiPB-based HEV battery packs. Part 3. State and parameter estimation*, J. Power Sources 134(2) (2004) 277–292.
26. Zhao S., Duncan S. R., Howey D. A., *Observability analysis and state estimation of lithium-ion batteries in the presence of sensor biases*, IEEE Trans. Control Syst. Technol. 25(1) (2017) 326–333.
27. Mehra R. K., *On the identification of variances and adaptive Kalman filtering*, IEEE Trans. Autom. Control 15(2) (1970) 175–184.
28. Mohamed A. H., Schwarz K. P., *Adaptive Kalman filtering for INS/GPS*, Journal of Geodesy 73 (1999) 193–203.
29. Huber P. J., *Robust estimation of a location parameter*, Annals of Mathematical Statistics 35(1) (1964) 73–101.
30. Diehl M., Bock H. G., Schlöder J. P., *A real-time iteration scheme for nonlinear optimization in optimal feedback control*, SIAM J. Control Optim. 43(5) (2005) 1714–1736.
31. Nocedal J., Wright S. J., *Numerical Optimization*, 2nd ed., Springer, 2006.
32. Li Y., Vilathgamuwa D. M., Wikner E., Wei Z., Zhang X., Thiringer T., Wik T., Zou C., *Electrochemical model-based fast charging: physical constraint-triggered PI control*, IEEE Trans. Energy Convers. 36(4) (2021) 3208–3220.
