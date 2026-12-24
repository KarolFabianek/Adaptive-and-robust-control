# Skrypt wykładu

**Zarządzanie termiczne baterią pojazdu elektrycznego z zastosowaniem Gain Scheduling**

Karol Fabianek, Paweł Fortuna. Sterowanie adaptacyjne i odporne, Politechnika Opolska, WEAiI.

Prezentacja: `BTMS_WYKLAD_FABIANEK_FORTUNA.pptx`, 55 slajdów. Mowa trwa około 36 min przy tempie 130 słów na minutę, 3 pokazy w MATLAB-ie około 6 min, razem z przejściami między slajdami około 45 min. Czwarty pokaz, model Simulink, jest opcjonalny.

## Podział na osoby

| Osoba | Slajdy | Liczba slajdów | Czas mówienia |
|---|---|---:|---:|
| Karol Fabianek | 1-14, 26-32, 44-51, 55 | 30 | około 19 min |
| Paweł Fortuna | 15-25, 33-43, 52-54 | 25 | około 17 min |

## Przebieg wykładu

| Slajdy | Część | Prowadzi | Pokaz w MATLAB-ie |
|---|---|---|---|
| 1-4 | Wprowadzenie | Karol Fabianek | nie |
| 5-14 | Model obiektu | Karol Fabianek | nie |
| 15-25 | Sterowanie | Paweł Fortuna | po slajdzie 21 |
| 26-32 | Szybkie ładowanie | Karol Fabianek | po slajdzie 30 |
| 33-43 | Adaptacja i trwałość | Paweł Fortuna | po slajdzie 40 |
| 44-51 | Odporność i walidacja | Karol Fabianek | po slajdzie 50, opcjonalnie |
| 52-54 | Podsumowanie | Paweł Fortuna | nie |
| 55 | Podsumowanie | Karol Fabianek | nie |

## Tekst slajd po slajdzie

## Część: Wprowadzenie

### Slajd 1. Zarządzanie termiczne baterią pojazdu elektrycznego z zastosowaniem Gain Scheduling

**Mówi: Karol Fabianek**

Dzień dobry. Nazywam się Karol Fabianek, a to Paweł Fortuna. Tematem wykładu jest zarządzanie termiczne baterią pojazdu elektrycznego z zastosowaniem gain schedulingu, czyli harmonogramowania nastaw regulatora. Rozszerzamy go o sterowanie ładowaniem z ograniczeniem starzenia. Pytanie przewodnie brzmi: jak sterować prądem, napięciem, stanem naładowania i temperaturą pakietu, aby po dziesięciu latach eksploatacji bateria zachowała co najmniej osiemdziesiąt procent pojemności? Teorię ilustrujemy wynikami symulacji i krótkimi pokazami w MATLAB-ie.

### Slajd 2. Od modelu pakietu do trwałości w horyzoncie 10 lat

**Mówi: Karol Fabianek**

Wykład ma sześć części. Najpierw problem i cel. Potem model obiektu: elektryczny, cieplny, model anody i model starzenia. W trzeciej części Paweł omówi regulator z harmonogramem nastaw. Następnie pokażę, jak strategie ładowania zachowują się przy niskiej i wysokiej temperaturze. Piąta część to adaptacja: identyfikacja parametrów i nadrzędna pętla stanu zdrowia. Na końcu sprawdzimy odporność wyników na niepewność modelu i sformułujemy wnioski.

### Slajd 3. Dlaczego bateria EV potrzebuje BTMS?

**Mówi: Karol Fabianek**

Dlaczego bateria potrzebuje układu BTMS? Szybkie ładowanie to duży prąd, a straty Joule'a rosną z kwadratem prądu. Temperatura decyduje o bezpieczeństwie i o tempie starzenia. Chłodzenie nie jest darmowe, bo pompa i sprężarka pobierają energię. Ograniczenie prądu zmniejsza ciepło, ale wydłuża ładowanie. Schemat pokazuje dwa kanały sterowania: sterownik zmienia prąd ładowarki i wydajność chłodzenia. Sterownik szuka więc kompromisu między czasem ładowania, temperaturą, energią chłodzenia i trwałością.

### Slajd 4. Wymagania dla układu sterowania

**Mówi: Karol Fabianek**

Założenia są cztery. Pierwsze: SOH, czyli pojemność względna, ma po dziesięciu latach wynosić co najmniej osiemdziesiąt procent. To ostrzejsze niż typowa gwarancja producentów, która mówi o siedemdziesięciu procentach po ośmiu latach. Drugie: walczymy o pojemność, więc rozbijamy jej utratę na trzy mechanizmy. Trzecie: sterujemy parametrami ładowania, prądem, napięciem fazy CV, oknem SOC, momentem ładowania i temperaturą przy ładowaniu. Czwarte: pilnujemy nominalnej temperatury, czyli rdzeń poniżej czterdziestu stopni. Obiektem jest pakiet 96s50p, 345,6 V, 175 Ah, około 60 kWh.

## Część: Model obiektu

### Slajd 5. Pakiet referencyjny Li-ion 96s50p

**Mówi: Karol Fabianek**

Obiektem jest referencyjny pakiet 96s50p. Pięćdziesiąt ogniw łączymy równolegle w sekcję, a dziewięćdziesiąt sześć sekcji szeregowo, razem 4800 ogniw typu 18650. Daje to 345,6 V, 175 Ah, 60,48 kWh i rezystancję 53,76 miliomów. Zasada jest prosta: połączenie szeregowe zwiększa napięcie i rezystancję, a równoległe pojemność i zmniejsza rezystancję. Parametry ogniwa są założeniem projektowym, a nie danymi konkretnego producenta. Rezystancję ogniwa, 28 miliomów, dzielimy na część omową, 18 miliomów, i polaryzacyjną z gałęzią RC o stałej czasowej 40 sekund. Model pakietu traktujemy jak jedno zastępcze ogniwo, którego parametry przeskalowano przez liczbę gałęzi szeregowych i równoległych. To uproszczenie omówimy przy ograniczeniach modelu.

### Slajd 6. Zjawiska uwzględnione w modelu

**Mówi: Karol Fabianek**

Ten slajd zestawia zjawiska, które uwzględnia model. Dynamikę elektryczną opisuje krzywa napięcia obwodu otwartego i obwód RC, dzięki czemu można modelować pełne ładowanie CC-CV z ograniczeniem 4,2 V na ogniwo. Rezystancja zależy od temperatury według prawa Arrheniusa, a jej parametry można identyfikować na bieżąco metodą RLS. Temperatury rdzenia nie da się zmierzyć, więc estymuje ją obserwator. Stan zdrowia zmienia pojemność i rezystancję, a samo starzenie opisuje model półempiryczny z trzema składowymi.

### Slajd 7. Model 1RC, krzywa OCV i ładowanie CC-CV

**Mówi: Karol Fabianek**

Model elektryczny to obwód zastępczy z jedną gałęzią RC. Napięcie na zaciskach to suma napięcia obwodu otwartego, napięcia na gałęzi RC i spadku na rezystancji omowej. Gałąź RC dyskretyzujemy dokładnie, a stan naładowania liczymy z całki prądu odniesionej do aktualnej pojemności, która maleje wraz ze starzeniem. Ładowanie odbywa się w schemacie CC-CV: najpierw stałym prądem do 300 amperów, czyli około 1,7C, a po osiągnięciu 4,2 V na ogniwo stałym napięciem, aż prąd spadnie do C/20. Wykresy pokazują krzywą napięcia obwodu otwartego i potencjał anody. Ten sam stan naładowania wyznacza więc napięcie ogniwa i bezpieczny prąd ładowania.

### Slajd 8. Model dwuwęzłowy: rdzeń i powierzchnia

**Mówi: Karol Fabianek**

Model cieplny ma dwa węzły: rdzeń i powierzchnię. Ciepło powstaje w rdzeniu jako straty I kwadrat R. Przez przewodność między rdzeniem a powierzchnią płynie do powierzchni, a tam odbiera je otoczenie i układ chłodzenia. Pojemność cieplną pakietu dzielimy: 76 procent na rdzeń i 24 procent na powierzchnię. To ważne dla sterowania, bo chłodzenie działa na powierzchnię, a ciepło powstaje w rdzeniu. Przy 300 amperach rdzeń jest około 3 kelwiny cieplejszy od powierzchni. Równania całkujemy niejawną metodą Eulera, która jest stabilna przy każdym kroku. Z punktu widzenia sterowania jest to obiekt drugiego rzędu z dwoma biegunami: szybkim, o stałej czasowej około 23 sekund, związanym z wymianą ciepła między rdzeniem a powierzchnią, i wolnym, rzędu dwóch godzin, związanym ze stygnięciem pakietu do otoczenia.

### Slajd 9. Straty rosną z kwadratem prądu, rezystancja rośnie w zimnie

**Mówi: Karol Fabianek**

Źródłem ciepła są straty. Lewy wykres pokazuje, że rosną z kwadratem prądu: dwa razy większy prąd to około cztery razy więcej ciepła. Przy 300 amperach to około 4,8 kilowata. Jeśli ograniczymy prąd do 210 amperów, ciepła jest o około 51 procent mniej. Prawy wykres pokazuje rezystancję w funkcji temperatury. Opisujemy ją prawem Arrheniusa, więc w zerze stopni jest ponad dwukrotnie większa niż w 25 stopniach. Linia przerywana to prosty model liniowy, który w zimnie wyraźnie ją zaniża.

### Slajd 10. Ograniczona moc chłodzenia i nasycenie

**Mówi: Karol Fabianek**

Elementem wykonawczym jest układ chłodzenia cieczą z chillerem oraz grzałka. Sygnał sterujący przyjmuje wartości od minus jeden do jeden: ujemne oznaczają grzanie, dodatnie chłodzenie. Odbiór ciepła wynosi Gcool razy u razy różnica temperatur powierzchni i cieczy, ale nie więcej niż 6,5 kilowata. Wykres pokazuje to nasycenie dla trzech wartości sterowania. Kluczowa obserwacja dla sterowania: pochodna odbioru ciepła po sterowaniu zależy od temperatury powierzchni. Wzmocnienie obiektu zmienia się więc z punktem pracy, a różnica Ts minus temperatura cieczy staje się zmienną harmonogramu. Ta nieliniowość jest podstawą całego podejścia. Zamiast jednego modelu liniowego mamy rodzinę modeli sparametryzowaną przez rho, a regulator dobiera nastawy do aktualnego punktu pracy.

### Slajd 11. Anoda pracuje tylko około 100 mV nad potencjałem litu

**Mówi: Karol Fabianek**

To pierwsza ciekawostka. Anoda grafitowa przy wysokim SOC pracuje tylko około stu miliwoltów nad potencjałem metalicznego litu. Podczas ładowania spadek napięcia na rezystancji anody obniża ten potencjał. Gdy zejdzie poniżej zera, lit zamiast wnikać w grafit osadza się na jego powierzchni. Część tego litu traci się bezpowrotnie, a w skrajnych przypadkach rosną dendryty. Mapa pokazuje największy bezpieczny prąd. Przy 25 stopniach to 1,85C, a przy zerze tylko 0,29C. Wniosek praktyczny: zimą nawet wolne ładowanie z wallboxa do stu procent może litować anodę.

### Slajd 12. Postój naładowanej baterii zużywa ją bardziej niż jazda

**Mówi: Karol Fabianek**

Model starzenia ma trzy składowe: kalendarzową, która rośnie jak czas do potęgi 0,75, cykliczną, która rośnie jak pierwiastek z liczby cykli, oraz litowanie. Mapa pokazuje utratę pojemności po dziesięciu latach samego postoju w stałej temperaturze i przy stałym SOC. Ciekawostka: bateria stojąca przy stu procentach SOC starzeje się około 1,7 raza szybciej niż przy pięćdziesięciu, a każde dziesięć stopni ponad dwukrotnie zwiększa utratę pojemności. To najtańsze pokrętła trwałości, bo nie wymagają mocniejszego chłodzenia.

### Slajd 13. Czynniki przyspieszenia starzenia

**Mówi: Karol Fabianek**

Model starzenia opiera się na metodzie czasu zastępczego. Każdą minutę eksploatacji przeliczamy na czas, jaki dałby to samo zużycie w warunkach odniesienia: 25 stopni i 50 procent SOC. Temperatura działa przez prawo Arrheniusa z energią aktywacji 58 kilodżuli na mol, tak jak w modelu Schmalstiega, co daje nieco ponad dwukrotny wzrost utraty pojemności na każde 10 kelwinów. Napięcie, czyli SOC, działa przez napięcie spoczynkowe ogniwa, również według Schmalstiega: przy stu procentach utrata jest około 1,7 raza większa. Ważny szczegół: czynniki podnosimy do potęgi jeden przez wykładnik prawa potęgowego. Dzięki temu czynnik dwa oznacza dwa razy większą utratę pojemności, a nie dwa razy dłuższy czas zastępczy. Starzenie cykliczne liczymy w cyklach zastępczych, ważonych temperaturą, prądem i zakresem SOC. Dopiero zsumowany czas zastępczy wstawiamy do prawa potęgowego. Dzięki temu można poprawnie łączyć lato z zimą i postój z jazdą. Model skalibrowaliśmy tak, aby dawał 9 procent utraty po dziesięciu latach w 25 stopniach i 12 procent po tysiącu cykli.

### Slajd 14. Zużycie baterii ma minimum w funkcji temperatury ładowania

**Mówi: Karol Fabianek**

Druga ciekawostka z modelu: istnieje optymalna temperatura szybkiego ładowania. Wykres pokazuje zużycie baterii na jedno ładowanie w funkcji temperatury ogniwa. Lewe ramię tworzy litowanie, które rośnie w zimnie. Prawe ramię to wzrost warstwy SEI, który przyspiesza w cieple. Optimum przesuwa się z prądem: dla 0,5C to około 5 stopni, dla 1C 14, a dla 1,71C 22 stopni. Ten kształt V jakościowo potwierdzają badania post-mortem Waldmanna z 2014 roku. Wniosek: im szybciej ładujemy, tym cieplejsza powinna być bateria. Oddaję głos Pawłowi.

## Część: Sterowanie

### Slajd 15. Trzy pętle sterowania w trzech skalach czasu

**Mówi: Paweł Fortuna** (zmiana prowadzącego)

Sterowanie ma trzy warstwy o różnych skalach czasu. Pętla szybka działa co sekundę: regulator PI chłodzenia z harmonogramem nastaw, feedforward od strat cieplnych, anti-windup, warstwowy limit prądu i obserwator. Pętla średnia działa na poziomie sesji i doby: ustala okno SOC, moment ładowania w domu i podgrzewanie przed szybkim ładowaniem. Pętla wolna działa raz w miesiącu: estymator RLS ocenia stan zdrowia, a regulator PI porównuje go z planem i ustawia jeden parametr, poziom ochrony lambda. Rozdzielenie skal czasu upraszcza syntezę, bo każda pętla widzi szybsze jako już ustalone.

### Slajd 16. Nastawy PI zależne od punktu pracy

**Mówi: Paweł Fortuna**

Jak już powiedział Karol, wzmocnienie chłodzenia maleje, gdy powierzchnia stygnie, bo maleje różnica temperatur rho. Regulator o stałych nastawach dobrany dla gorącego dnia będzie więc zbyt wolny w chłodny dzień. Gain scheduling rozwiązuje to w prosty sposób. Nastawy PI mnożymy przez współczynnik k równy 17 przez rho, ograniczony do przedziału od 1 do 3. Wykresy pokazują Kp i Ki w funkcji rho. To adaptacja w torze otwartym: nie identyfikujemy modelu online, tylko korzystamy ze znanej fizyki chłodzenia i mierzalnej temperatury powierzchni.

### Slajd 17. Dobór nastaw i weryfikacja harmonogramu

**Mówi: Paweł Fortuna**

Jak dobraliśmy nastawy? Regulator PI dostroiliśmy w punkcie projektowym: rho równe 17 kelwinów, czyli 35 stopni powierzchni przy 18 stopniach cieczy. Harmonogram utrzymuje stały iloczyn Kp razy Gcool razy rho, czyli stałe wzmocnienie pętli otwartej. Trzy karty pokazują nastawy w trzech punktach pracy. Co potwierdziła analiza? Pulsacja odcięcia GS pozostaje stała, 2,61 miliradiana na sekundę aż do 13,8 kelwina, gdzie chłodzenie osiąga 6,5 kilowata. PI przy 6 kelwinach spada do 0,88. We wszystkich 33 punktach pracy bieguny są stabilne. Stabilność przy zmiennym rho potwierdza wspólna funkcja Lapunowa, którą pokażę za chwilę.

### Slajd 18. GS utrzymuje stałą pulsację odcięcia pętli chłodzenia

**Mówi: Paweł Fortuna**

Przejdźmy do analizy częstotliwościowej regulatora chłodzenia. Zlinearyzowaliśmy pętlę w 33 punktach pracy i policzyliśmy charakterystyki częstotliwościowe bez Control System Toolbox. Przy stałych nastawach pulsacja odcięcia spada razem z rho: przy 6 kelwinach PI ma 0,88 miliradiana na sekundę, czyli trzy razy mniej niż GS. GS utrzymuje 2,61. Wykres pomija limit mocy chłodzenia. Z tym limitem przy 17 kelwinach oba regulatory mają 2,33. Zapas fazy wynosi około 90 stopni w całym zakresie. Analizę prowadzimy na modelu zlinearyzowanym w punkcie pracy, z transmitancją od sterowania chłodzeniem do temperatury rdzenia.

### Slajd 19. Odpowiedź na zakłócenie i symulacja nieliniowa

**Mówi: Paweł Fortuna**

Ten sam efekt widać w dziedzinie czasu. Po lewej odpowiedź temperatury rdzenia na skok strat cieplnych o jeden kilowat. W chłodnym punkcie pracy, przy rho równym 5 kelwinów, PI pozwala na prawie dwa i pół kelwina przyrostu, a GS na około 1,3. Po prawej czas powrotu: dla PI rośnie do ponad dwóch godzin, dla GS zostaje około 80 minut. W tabeli wynik symulacji nieliniowej. Przy 25 stopniach GS trzyma rdzeń o 0,58 kelwina chłodniej. W punkcie projektowym, przy 35 stopniach, różnica wynosi tylko 0,25 kelwina. Tak właśnie powinien zachowywać się harmonogram nastaw.

### Slajd 20. GS pozostaje stabilny przy szybkich zmianach ρ

**Mówi: Paweł Fortuna**

Stabilność w każdym punkcie pracy osobno nie gwarantuje stabilności przy szybkich zmianach rho. Dlatego szukamy jednej wspólnej funkcji Lapunowa. Znaleźliśmy ją dla 952 wariantów pętli, z niepewnością przewodności cieplnych 20 procent. Po prawej widać, że przy losowych skokach rho funkcja maleje szybciej niż gwarantowana granica. Środkowy wykres pokazuje dopuszczalne opóźnienie. W najgorszym przypadku to 6,2 minuty. Analiza dotyczy modelu liniowego na siatce punktów, bez nasycenia sterowania.

### Slajd 21. PI i GS bez nadzoru prądu przy 25°C

**Mówi: Paweł Fortuna**

Uczciwe porównanie PI i GS bez nadzoru prądu i bez feedforwardu. Przy 25 stopniach PI osiąga 35,29, a GS 34,71 stopnia przy tym samym czasie ładowania. Wykres pokazuje sygnał chłodzenia: GS reaguje wcześniej i mocniej, bo w chłodniejszym punkcie pracy ma większe nastawy. Przy 15 stopniach GS utrzymuje rdzeń o 0,37 kelwina chłodniejszy. W punkcie projektowym, przy 35 stopniach, oba regulatory są praktycznie równe. Dokładnie tego oczekujemy od harmonogramu nastaw.

> **Pokaz w MATLAB, około 2 min.** Skrypt lab2_regulator_pi_gs: sekcja 2 rysuje harmonogram Kp(ρ) i Ki(ρ), sekcja 5 wypisuje pulsację odcięcia PI i GS dla ρ = 6, 10 i 17 K. Pokazujemy, że GS zachowuje 2,67 mrad/s, a PI przy 6 K spada do 0,88 mrad/s. Skrypt podaje pierwszy punkt siatki częstotliwości, dlatego wynik różni się od 2,61 mrad/s z analizy dokładnej.

### Slajd 22. Regulator PI z anti-windupem i sprzężeniem w przód

**Mówi: Paweł Fortuna**

Struktura regulatora. Mierzymy temperaturę powierzchni i prąd. Temperaturę rdzenia, której nie da się zmierzyć, estymuje obserwator. Harmonogram wylicza nastawy, regulator PI liczy sterowanie, a chłodzenie oddziałuje na pakiet. Mamy działanie odwrotne: gdy temperatura rośnie, uchyb jest dodatni i chłodzenia jest więcej. Anti-windup zatrzymuje całkowanie, gdy pogłębiałoby nasycenie, czyli gdy chłodzenie pracuje już na sto procent. Feedforward reaguje na obliczone straty I kwadrat R, zanim temperatura w ogóle wzrośnie. To trzy różne mechanizmy, więc nie przypisujemy ich efektów samemu gain schedulingowi.

### Slajd 23. Obserwator temperatury rdzenia

**Mówi: Paweł Fortuna**

Regulator potrzebuje temperatury rdzenia, ale czujniki znajdują się na powierzchni ogniw. Stosujemy obserwator zredukowanego rzędu oparty na bilansie energii rdzenia. Jego wejściami są zmierzona temperatura powierzchni i estymowane straty cieplne. Równanie błędu estymacji jest liniowe i nie zależy od sterowania, a błąd zanika ze stałą czasową równą stosunkowi pojemności cieplnej rdzenia do przewodności między rdzeniem a powierzchnią, czyli około 95 sekund. To wystarczająco szybko w porównaniu z sesją ładowania trwającą około 20 minut. Jeśli straty są oszacowane z błędem, pojawia się błąd ustalony równy temu błędowi podzielonemu przez przewodność. W teście z początkowym błędem 5 kelwinów po dziesięciu minutach błąd spada poniżej 0,1 kelwina.

### Slajd 24. Nadzór prądu jako drugi kanał sterowania

**Mówi: Paweł Fortuna**

Temperaturą możemy sterować na dwa sposoby. Chłodzenie zwiększa odbiór ciepła, a redukcja prądu zmniejsza jego wytwarzanie. Oba kanały mają inne koszty: chłodzenie kosztuje energię, a redukcja prądu, czas kierowcy. Nadzór termiczny włącza się dopiero przy 36,5 stopnia i liniowo redukuje prąd do 110 amperów przy 39,5 stopnia. Typowy BMS ma dodatkowo statyczną tablicę prądów dla niskich temperatur. W naszej strategii LIFE dochodzi limit z potencjału anody, który sam maleje w zimnie i przy wysokim SOC.

### Slajd 25. Warstwowe ograniczenie prądu ładowania

**Mówi: Paweł Fortuna**

Prąd ładowania wybieramy jako minimum sześciu limitów. Limit bazowy to możliwości stacji lub wallboxa. Profil SOC redukuje prąd powyżej 70 procent. Nadzór termiczny redukuje prąd między 36,5 a 39,5 stopnia. Tablica typowego BMS ogranicza prąd na zimno. Faza CV pilnuje napięcia 4,2 V. Nowością jest limit anody: największy prąd, przy którym potencjał anody zostaje co najmniej piętnaście miliwoltów nad zerem. Nie pochodzi on z tablicy, tylko z modelu, więc sam maleje w zimnie, przy wysokim SOC i gdy bateria się starzeje. Formalnie jest to sterowanie z ograniczeniami realizowane operatorem minimum. Każde ograniczenie jest niezależnym zabezpieczeniem, a zadany prąd jest największą wartością dopuszczalną jednocześnie dla wszystkich. Oddaję głos Karolowi.

## Część: Szybkie ładowanie

### Slajd 26. Każda strategia dodaje jeden mechanizm

**Mówi: Karol Fabianek** (zmiana prowadzącego)

Porównujemy warianty, z których każdy dodaje jeden mechanizm. Punktem odniesienia jest CC, czyli stałe chłodzenie bez regulatora. Następnie regulator PI o stałych nastawach i GS z harmonogramem. GS-SAFE dodaje feedforward i nadzór prądu. STD to typowy BMS z tablicą prądów, który w domu ładuje od razu do 90 lub 100 procent. LIFE i LIFE-ADAPT to proponowane strategie ochrony baterii. Pierwsze cztery warianty porównują regulatory chłodzenia, a dwa ostatnie politykę ładowania.

### Slajd 27. Dwie skale badań: sesja ładowania i 10 lat

**Mówi: Karol Fabianek**

Eksperyment ma dwie skale. Pierwsza to pojedyncza sesja szybkiego ładowania: sześć strategii w sześciu temperaturach od minus dziesięciu do czterdziestu stopni, z krokiem jednej sekundy. Druga to dziesięć lat eksploatacji: cztery strategie w trzech klimatach, Opole, Madryt i Dubaj. Klimaty modelujemy jako sinusoidę roczną i dobową. To kontrolowane scenariusze porównawcze, a nie rzeczywiste dane pogodowe. Mierzymy maksymalną temperaturę rdzenia, czas ładowania, energię chłodzenia i stan zdrowia po dziesięciu latach.

### Slajd 28. Temperatura rdzenia i prąd ładowania przy 35°C

**Mówi: Karol Fabianek**

Sesja ładowania przy 35 stopniach. Bez regulatora rdzeń osiąga 43,7 stopnia i przekracza kryterium czterdziestu stopni po kilku minutach. Regulator PI trzyma 36,2, GS 35,9, a GS z feedforwardem 35,1 stopnia. Wszystkie te warianty nie wydłużają ładowania. Prawy wykres pokazuje prąd. Warianty z profilem SOC zaczynają redukować prąd po 70 procentach. Strategia LIFE nie ma sztywnego profilu i ładuje pełnym prądem do końca, bo potencjał anody w tej temperaturze na to pozwala.

### Slajd 29. Temperatura i czas ładowania przy 35°C

**Mówi: Karol Fabianek**

Ten slajd zestawia maksymalne temperatury przy 35 stopniach i ładowaniu od 20 do 80 procent. Strategie z regulatorem mieszczą się w okolicy 36 stopni. Kryterium czterdziestu stopni przekracza tylko wariant bez regulatora: 45,1 stopnia. Typowy BMS ładuje się 22,7 minuty. LIFE jest najchłodniejszy, 32,3 stopnia, bo chłodzi pakiet już w drodze do ładowarki, i najszybszy: 21,1 minuty. To wyniki modelu, a nie pomiary pojazdu.

### Slajd 30. Podgrzewanie w drodze skraca ładowanie ponad dwukrotnie

**Mówi: Karol Fabianek**

Pierwszy scenariusz: zero stopni, kierowca jedzie autostradą do szybkiej ładowarki. Typowy BMS ładuje zimną baterię według tablicy, więc trwa to 46,7 minuty. Przy wysokim SOC anoda i tak lekko się lituje, 47 ppm. Strategia LIFE wie z nawigacji, że zbliża się ładowarka, i w czasie piętnastominutowego dojazdu grzeje pakiet. Zużywa na to 1,23 kWh, czyli około dwóch procent pojemności. Potem ładuje się w 21,7 minuty bez litowania. Dla porównania: ładowanie bez żadnej ochrony anody zużywa baterię około 24 razy bardziej. Warto spojrzeć na przebieg potencjału anody. Dla typowego BMS spada on poniżej zera pod koniec ładowania, czyli wtedy, gdy SOC jest już wysoki, a bateria wciąż chłodna.

> **Pokaz w MATLAB, około 2 min.** Skrypt lab3_ladowanie_i_anoda: sekcja 2 wypisuje bezpieczny prąd w funkcji temperatury, sekcja 3 porównuje STD-90 i LIFE przy 0°C. Na wykresie widać spadek potencjału anody poniżej zera dla STD-90.

### Slajd 31. Zimna bateria nagrzewa się sama, ale wymaga limitu anody

**Mówi: Karol Fabianek**

Ten slajd odpowiada na pytanie, co się dzieje, gdy nie zdążymy podgrzać baterii. Jeśli ma ona 5 stopni, ładowanie bez limitu anody kosztuje 2253 ppm pojemności, a z limitem tylko 35 ppm. Ładowanie trwa wtedy o 8,5 minuty dłużej. Ciekawostka: zimna bateria nagrzewa się sama prądem ładowania, więc limit anody działa głównie przez pierwsze minuty. Powyżej 33 stopni hamuje z kolei nadzór termiczny.

### Slajd 32. Czas ładowania i zużycie baterii dla 6 strategii

**Mówi: Karol Fabianek**

Ten slajd zestawia sześć strategii w sześciu temperaturach otoczenia. Po lewej czas ładowania, po prawej zużycie baterii na sesję w skali logarytmicznej. Bez ochrony anody zużycie w zimnie rośnie o dwa rzędy wielkości. Typowa tablica BMS chroni, ale kosztem czasu. Przy minus dziesięciu stopniach nie kończy ładowania nawet w ciągu dwóch godzin, dlatego jej punkt jest obcięty na wartości 120 minut. Strategia LIFE utrzymuje od 21 do 22 minut w całym zakresie od minus dziesięciu do czterdziestu stopni. Oddaję głos Pawłowi.

## Część: Adaptacja i trwałość

### Slajd 33. Rekurencyjna metoda najmniejszych kwadratów

**Mówi: Paweł Fortuna** (zmiana prowadzącego)

Gain scheduling to adaptacja w torze otwartym, bo korzysta ze znanej zależności wzmocnienia od punktu pracy. Gdy parametry zmieniają się w nieznany sposób, potrzebna jest identyfikacja. Stosujemy rekurencyjną metodę najmniejszych kwadratów z zapominaniem. W każdym kroku estymata parametrów jest korygowana o błąd predykcji pomnożony przez wzmocnienie, które zależy od macierzy kowariancji. Współczynnik zapominania lambda mniejszy od jedności sprawia, że stare pomiary tracą wagę, a pamięć estymatora wynosi około jeden przez jeden minus lambda próbek. Używamy tego algorytmu dwukrotnie: do parametrów ogniwa z krokiem jednej sekundy i do stanu zdrowia baterii z krokiem jednego miesiąca.

### Slajd 34. Estymator RLS śledzi parametry ogniwa

**Mówi: Paweł Fortuna**

Tak działa ten algorytm dla parametrów ogniwa. Model ARX z trzema parametrami jest dokładny dla obwodu RC, a estymator RLS liczy je w każdej sekundzie z prądu i napięcia. W trzydziestej minucie testu rezystancje rosną skokowo o trzydzieści procent, co odpowiada spadkowi temperatury albo starzeniu. Estymator z zapominaniem dochodzi do 23,2 miliomów przy prawdziwej wartości 23,3. Bez zapominania zostaje na 19,9, bo uśrednia całą historię. Wniosek: estymator bez zapominania nigdy nie zauważy starzenia baterii.

### Slajd 35. Metoda wieloskalowa: dwa dni reprezentują miesiąc

**Mówi: Paweł Fortuna**

Przechodzę do symulacji dziesięciu lat. Nie da się liczyć dziesięciu lat z krokiem jednej sekundy, dlatego stosujemy metodę wieloskalową. W każdym miesiącu symulujemy dwa reprezentatywne dni. Pierwszy to dzień roboczy: dwa dojazdy po pół godziny, praca bez ładowarki i wieczór w domu z wallboxem. Drugi to dzień w trasie: 150 kilometrów autostradą, szybkie ładowanie i powrót. Stres starzenia mnożymy przez liczbę dni w miesiącu, aktualizujemy SOH, a nowe SOH zmienia pojemność i rezystancję w kolejnym miesiącu. Każda strategia przejeżdża dokładnie ten sam dystans. Porównujemy trzy klimaty: Opole, Madryt i Dubaj.

### Slajd 36. Nadrzędna pętla stanu zdrowia baterii

**Mówi: Paweł Fortuna**

Teraz nadrzędna pętla stanu zdrowia. Raz w miesiącu system zarządzania baterią mierzy pojemność, ale ten pomiar jest zaszumiony. Estymator RLS z zapominaniem 0,85 wyznacza poziom i trend stanu zdrowia. Wartość zadaną tworzy trajektoria odniesienia, która po dziesięciu latach kończy się na 82 procentach, czyli z dwoma punktami zapasu. Jej wykładnik 0,65 odpowiada naturalnemu kształtowi starzenia, więc regulator nie reaguje nerwowo na szybszy spadek w pierwszym roku. Regulator PI przelicza uchyb na jeden parametr: poziom ochrony lambda od zera do jednego. Lambda równa zero oznacza komfort, czyli ładowanie do 85 procent i pełny prąd. Lambda równa jeden to pełna ochrona: ładowanie do 65 procent, prąd szybkiego ładowania 165 amperów i chłodzenie postoju od 22 stopni.

### Slajd 37. Stan zdrowia baterii: 5 strategii w 3 klimatach

**Mówi: Paweł Fortuna**

Oto główny wynik dla trwałości. W Opolu cel spełnia każda strategia, bo chłodny klimat sam chroni baterię. W Madrycie odpada ładowanie do stu procent: 79,9 procent. Już ograniczenie do dziewięćdziesięciu daje 83,4, a LIFE 86,1 procent. W Dubaju typowy BMS kończy z 64,4 procent, wersja z limitem dziewięćdziesięciu procent z 68,8, LIFE z 76,4. Dopiero pętla adaptacyjna utrzymuje 80,5 procent, a LIFE-PRO, o którym powiem za chwilę, 81,5 procent. Linia kropkowana to trajektoria odniesienia, którą śledzi regulator nadrzędny. Różnice między klimatami wynikają głównie z temperatury postoju, bo przez większość doby samochód stoi, a starzenie kalendarzowe rośnie wykładniczo z temperaturą.

### Slajd 38. Składniki utraty pojemności po 10 latach

**Mówi: Paweł Fortuna**

Skąd się bierze utrata pojemności? Pomarańczowa część to starzenie kalendarzowe, niebieska cykliczne, czerwona litowanie. W gorącym klimacie dominuje starzenie kalendarzowe: w Dubaju przy ładowaniu do stu procent to 22,2 punktu procentowego. Pętla adaptacyjna zmniejsza je do 11,8. W zimnym klimacie problemem jest litowanie: w Opolu typowy BMS traci 3,6 punktu przez zimowe ładowanie do stu procent. Część cykliczna jest prawie stała, bo zależy głównie od przejechanych kilometrów. Strategia LIFE nie lituje anody w żadnym klimacie.

### Slajd 39. Najwięcej daje niższy docelowy SOC

**Mówi: Paweł Fortuna**

Sprawdziliśmy też, ile daje każdy mechanizm osobno. Zaczynamy od typowego BMS i dodajemy je po kolei. Największy zysk, od 4,7 do 7,2 punktu procentowego, daje niższy docelowy SOC. Drugie jest ładowanie tuż przed wyjazdem. Limit anody lekko obniża SOH, bo cieplejsza bateria szybciej się starzeje, ale skraca ładowanie zimą. Pętla stanu zdrowia działa tam, gdzie trzeba: w Dubaju dodaje 4,1 punktu, a w Opolu i Madrycie oddaje nadwyżkę jako zasięg.

### Slajd 40. Poziom ochrony λ rośnie tylko wtedy, gdy jest to potrzebne

**Mówi: Paweł Fortuna**

Tak działa pętla adaptacyjna. Lewy wykres to poziom ochrony lambda. W Opolu i Madrycie bateria starzeje się wolniej niż plan, więc lambda spada do zera, a kierowca może ładować do 85 procent. Pętla oddaje nadwyżkę zdrowia jako komfort. W Dubaju uchyb staje się ujemny już w drugim roku, lambda rośnie i po trzech latach przekracza 0,95. To klasyczne nasycenie elementu wykonawczego: regulator robi wszystko, co może, i dlatego cel z zapasem, czyli 82 procent, jest nieosiągalny. Granica 80 procent zostaje jednak dotrzymana.

> **Pokaz w MATLAB, około 2 min.** Skrypt lab4_trwalosc_10_lat dla klimatu Dubaj: sekcja 2 liczy 10 lat dla pięciu strategii, sekcja 3 pokazuje przebieg λ, docelowego SOC i SOH na tle trajektorii odniesienia.

### Slajd 41. Energia, zasięg i czas ładowania

**Mówi: Paweł Fortuna**

Uczciwy bilans kosztów. Lewy wykres to energia zarządzania termicznego. W Dubaju pętla adaptacyjna zużywa 417 kWh rocznie, głównie na chłodzenie zaparkowanego auta podłączonego do sieci. To około dziesięciu procent energii jazdy. Środkowy wykres pokazuje średni SOC, czyli zapas zasięgu: w Dubaju spada do około sześćdziesięciu procent. Prawy pokazuje średni czas szybkiego ładowania w trasie: 35 minut, bo pętla obniża prąd. Ten czas zależy też od SOC przy przyjeździe. W klimacie umiarkowanym koszty są pomijalne.

### Slajd 42. LIFE-PRO chłodzi baterię także bez ładowarki

**Mówi: Paweł Fortuna**

Został jeden problem. W Dubaju auto stoi w pracy bez ładowarki i rdzeń dochodzi do 41,5 stopnia. Strategia LIFE-PRO chłodzi wtedy pakiet energią z baterii, gdy temperatura przekroczy 32 stopnie, a SOC jest wyższy niż 30 procent. Rdzeń zatrzymuje się na 33 stopniach, a SOH po dziesięciu latach rośnie z 80,5 do 81,5 procent. Kosztuje to 41 kilowatogodzin rocznie. Prawy wykres pokazuje dobór progu: im niższy, tym lepsza trwałość i większe zużycie energii.

### Slajd 43. Czas do spadku SOH do 80% i koszt na 100 km

**Mówi: Paweł Fortuna**

Te same wyniki wyrażone w latach. W Dubaju typowy BMS osiąga 80 procent po 5,1 roku, a LIFE-PRO po 11,6 roku. W Opolu strategie ochronne dają ponad dwadzieścia lat, ale to już ekstrapolacja modelu. Koszt zużycia baterii w Dubaju spada z około 34 do 17 złotych na sto kilometrów. Zakładamy 600 złotych za kilowatogodzinę baterii i złotówkę za kilowatogodzinę energii. Oddaję głos Karolowi.

## Część: Odporność i walidacja

### Slajd 44. Sprzężenie od SOH kompensuje błędy modelu starzenia

**Mówi: Karol Fabianek** (zmiana prowadzącego)

To najważniejszy wynik z punktu widzenia sterowania odpornego. Model starzenia jest niepewny, więc losujemy pięćdziesiąt pakietów. Zmieniamy współczynniki starzenia, rezystancje, przewodności cieplne i klimat. Losujemy nawet kształt krzywej degradacji. Regulator zna tylko wartości nominalne. Typowy BMS spełnia cel w 76 procentach przypadków, LIFE w 94, a LIFE-ADAPT w 98 procentach. Odchylenie standardowe maleje z 3,9 do 2,9 punktu procentowego, a najgorszy przypadek rośnie z 71,4 do 79,8 procent. Sprzężenie zwrotne od zmierzonego SOH kompensuje błędy modelu.

### Slajd 45. Co najbardziej wpływa na trwałość baterii?

**Mówi: Karol Fabianek**

Zmienialiśmy też po jednym parametrze naraz. Najsilniej działa liczba szybkich ładowań. Zmiana od zera do ośmiu miesięcznie przesuwa wynik typowego BMS o 9,4 punktu procentowego, a LIFE-ADAPT o 6,3. Dalej są temperatura klimatu i współczynniki starzenia. LIFE-ADAPT w każdym przypadku utrzymuje co najmniej 82,6 procent.

### Slajd 46. Pętla SOH jest tak dokładna jak pomiar pojemności w BMS

**Mówi: Karol Fabianek**

Pętla stanu zdrowia potrzebuje co miesiąc pomiaru pojemności, a BMS nie zna jej wprost. Liczy ją z całki prądu między dwoma odczytami napięcia spoczynkowego, które zamienia na SOC przez charakterystykę OCV. Lewy wykres pokazuje dokładność tego pomiaru. Im szersze okno SOC i dokładniejszy pomiar napięcia, tym mniejszy błąd. Przy oknie od 30 do 80 procent i szumie 5 miliwoltów odchylenie wynosi około 0,8 punktu procentowego, a estymator RLS dodatkowo je uśrednia. Inaczej jest z błędem stałym. Czujnik prądu, który zawyża pomiar o 2 procent, sprawia, że BMS widzi zdrowszą baterię. Pętla zmniejsza ochronę i rzeczywisty SOH w Dubaju spada z 80,5 do 79,6 procent. Wniosek dla sterowania jest ogólny: sprzężenie zwrotne jest tak dokładne jak pomiar. Czujnik prądu wymaga kalibracji lepszej niż 1 procent.

### Slajd 47. Awaria chłodzenia podczas szybkiego ładowania przy 35°C

**Mówi: Karol Fabianek**

Druga próba odporności to awaria. W trakcie szybkiego ładowania przy 35 stopniach sprawność chłodzenia spada do 20 procent, na przykład przez awarię pompy. Porównujemy cztery układy. Sam gain scheduling bez nadzoru prądu przekracza 42 stopnie. Regulator ślizgowy najdłużej trzyma temperaturę, dopóki chłodzenie ma zapas mocy. Układ adaptacyjny estymuje sprawność chłodzenia metodą RLS z bilansu ciepła powierzchni. Prawy wykres pokazuje, że po awarii estymata spada do 20 procent, a alarm pojawia się po 60 sekundach. Wtedy układ dobiera prąd do mocy, którą chłodzenie jest w stanie odebrać. W 200 losowych awariach bez nadzoru prądu 34 procent przypadków przekracza 40 stopni. Regulator ślizgowy ogranicza najwyższą temperaturę do 39,5 stopnia, a układ adaptacyjny do 36,2 stopnia, kosztem dłuższego ładowania.

### Slajd 48. NASA B0005: degradacja bliższa liniowej niż pierwiastkowej

**Mówi: Karol Fabianek**

Model porównaliśmy z prawdziwymi danymi NASA dla ogniwa B0005. Dopasowujemy model potęgowy na siedemdziesięciu procentach cykli i prognozujemy pozostałe trzydzieści, tak jak przy identyfikacji. Model liniowy ma błąd testowy 32 mAh, pierwiastkowy 81 mAh. Ciekawe, że najlepiej dopasowany wykładnik 1,54 prognozuje najgorzej, z błędem 138 mAh, to klasyczne przeuczenie. Widać też skoki pojemności po przerwach w cyklowaniu. Prawdziwe ogniwo nie musi więc trzymać się założonego kształtu. Dlatego Monte Carlo obejmuje oba warianty, a pętla adaptacyjna reaguje na pomiar, a nie na model.

### Slajd 49. Model starzenia na tle literatury i danych flotowych

**Mówi: Karol Fabianek**

Sprawdziliśmy też sam model starzenia. Lewy wykres porównuje starzenie kalendarzowe z modelem Schmalstiega i współpracowników, z którego pochodzi postać równań. Nasz model ma ten sam kształt w całym zakresie temperatury, ale na poziomie 0,62 wartości źródłowej, bo skalibrowaliśmy go na 9 procent po dziesięciu latach w 25 stopniach. Linia kropkowana to poprzednia wersja modelu: zaniżała wpływ temperatury, co w Dubaju dawało zbyt optymistyczne wyniki. Prawy wykres porównuje typowy BMS z danymi flotowymi firmy Geotab: 1,8 procent utraty rocznie w badaniu z 2024 roku i 2,3 procent w aktualizacji ze stycznia 2026. W klimacie umiarkowanym model daje od 1,3 do 2,0 procent, czyli nieco mniej. W upale jest bardziej pesymistyczny niż flota. Gdyby starzenie było takie jak w źródle, LIFE-PRO miałby w Dubaju 76 procent, a przewaga LIFE-ADAPT nad typowym BMS wzrosłaby z 11,7 do 17,3 punktu. Ranking strategii nie zależy więc od poziomu starzenia, a wartości bezwzględne wymagają kalibracji.

### Slajd 50. Niezależny model blokowy potwierdza wyniki

**Mówi: Karol Fabianek**

Wyniki sprawdziliśmy drugą, niezależną implementacją w postaci modelu blokowego w Simulinku. Harmonogram nastaw jest w nim tablicą k od rho, a stany przechowują elementy opóźnienia. Sesja przy zerze stopni trwa w obu implementacjach 1544 kroków, a największa różnica temperatury rdzenia wynosi około pięciu dziesięciomilionowych kelwina. Wynika ona wyłącznie z interpolacji tablicy harmonogramu. Wyniki nie zależą więc od sposobu implementacji algorytmu.

> **Pokaz opcjonalny w MATLAB, około 2 min, tylko przy zapasie czasu.** Skrypt lab5_simulink: otwarcie modelu blokowego, przycisk Run, podgląd bloku Scope z temperaturami i SOC, porównanie ze skryptem w Command Window.

### Slajd 51. Ograniczenia modelu i sposób ich weryfikacji

**Mówi: Karol Fabianek**

Krytyczna ocena. Współczynniki starzenia pochodzą z literatury, a nie z badań tego konkretnego ogniwa. Pomijamy gradient temperatury wewnątrz modułu i rozrzut rezystancji ogniw. Litowanie opisujemy modelem progowym, a nie pełnym modelem elektrochemicznym. Klimat to sinusoida bez nasłonecznienia, a charakterystykę OCV przyjmujemy bez histerezy. Jak się przed tym bronimy? Model przechodzi weryfikację numeryczną: bilans energii i ładunku, zbieżność względem kroku, ograniczenie napięcia i zbieżność obserwatora. Do tego Monte Carlo z dwoma kształtami degradacji, dane NASA i przede wszystkim pętla reagująca na zmierzone SOH. Uproszczenia sprawdziliśmy też wprost. Model czterech modułów chłodzonych szeregowo zmienia SOH po dziesięciu latach najwyżej o 0,2 punktu, a symulacja każdego dnia zamiast dwóch dni reprezentatywnych najwyżej o 0,09 punktu. Liczby służą do porównania strategii, a wartości bezwzględne wymagają kalibracji na konkretnym ogniwie. Oddaję głos Pawłowi.

## Część: Podsumowanie

### Slajd 52. Wszystkie wymagania spełnia tylko LIFE-PRO

**Mówi: Paweł Fortuna** (zmiana prowadzącego)

Wracamy do wymagań z początku wykładu. Pierwsze: 80 procent pojemności po dziesięciu latach. LIFE-PRO ma 89,1 procent w Opolu, 85,6 w Madrycie i 81,5 w Dubaju, a typowy BMS w Dubaju tylko 68,8. Drugie: utrzymanie pojemności. Strategie LIFE nie litują anody, a w Dubaju czas do 80 procent rośnie z 5,1 do 11,6 roku. Trzecie: sterowanie parametrami ładowania. Prąd wynika z potencjału anody, napięcie z fazy CV, a docelowy SOC i limit prądu DC ustawia pętla adaptacyjna. Czwarte: temperatura. Rdzeń w pracy nie przekracza 33 stopni przez dziesięć lat. Pokazujemy też granice. LIFE-ADAPT spełnia wymaganie SOH w Dubaju, ale po postoju rdzeń osiąga 41,5 stopnia. Dlatego wszystkie cztery wymagania we wszystkich klimatach spełnia tylko LIFE-PRO. Ostatni wiersz przypomina, że wynik w Dubaju zależy od dokładności czujnika prądu i od poziomu starzenia ogniwa.

### Slajd 53. Wnioski

**Mówi: Paweł Fortuna**

Podsumujmy w sześciu punktach. Po pierwsze, dominujący mechanizm starzenia zależy od klimatu: w gorącym jest to starzenie kalendarzowe, w zimnym litowanie anody. Po drugie, sposób ładowania ma większy wpływ niż samo chłodzenie: niższy docelowy SOC i ładowanie kończone przed wyjazdem podnoszą SOH w Madrycie o ponad sześć punktów procentowych. Po trzecie, temperatura szybkiego ładowania ma optimum, a podgrzanie skraca ładowanie zimą ponad dwukrotnie bez litowania. Po czwarte, gain scheduling wyrównuje dynamikę pętli chłodzenia, a wspólna funkcja Lapunowa potwierdza jej stabilność. Po piąte, sprzężenie od zmierzonego SOH czyni wynik odpornym na błędy modelu starzenia. Po szóste, w gorącym klimacie pętla osiąga nasycenie, więc wymaganie 80 procent jest spełnione z małym zapasem. Chłodzenie na postoju obniża temperaturę rdzenia do 33 stopni i daje 81,5 procent.

### Slajd 54. Bibliografia

**Mówi: Paweł Fortuna**

Na slajdzie jest literatura, na której oparliśmy wykład. Teoria gain schedulingu pochodzi z pracy Rugha i Shammy oraz podręczników Åströma. Model baterii i jej zarządzania opieramy na monografii Pletta. Modele starzenia i litowania pochodzą z prac Schmalstiega, Waldmanna, Wanga i Doyle'a, parametry cieplne ogniwa z pracy Lina i raportu Bhundiyi, a dane do walidacji z repozytorium NASA. Model cieplny ma strukturę z pracy Forgeza, a poziom starzenia porównaliśmy z pracą Keila i danymi flotowymi Geotab. Oddaję głos Karolowi.

### Slajd 55. Dziękujemy za uwagę

**Mówi: Karol Fabianek** (zmiana prowadzącego)

Dziękujemy za uwagę. Chętnie odpowiemy na pytania.

