# Firefly

Dziennik podróży na Androida i iOS.

[Makiety w Figmie](https://www.figma.com/design/YDkTKQvFAz0C03pz7VSTop?node-id=0-1) · [Backend](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web)

## Wymagania

- Flutter **3.50.1 stable** z Dartem **3.14.0**, dostępny w PATH.
- Git.
- Android Studio z dołączonym JDK i pakietami Android SDK: Platform 36, Build-Tools 36, Platform-Tools, Android Emulator oraz NDK **28.2.13676358**.
- Emulator, np. Pixel 8, albo telefon z włączonym debugowaniem USB.
- Do iOS: macOS, Xcode i symulator iPhone'a.

Pluginy Androida korzystają również z Platform 35 i CMake 3.22.1. Gradle pobiera je podczas pierwszego budowania. Potrzebny jest Internet i kilka GB wolnego miejsca. Obsługiwane systemy to Android od API 24 i iOS od wersji 15.5. MapLibre wymaga JDK co najmniej 21 do budowania Androida.

Sprawdzenie instalacji:

```sh
flutter --version
flutter doctor -v
```

NDK można zainstalować w Android Studio przez SDK Manager → SDK Tools → Show Package Details → NDK (Side by side). Jeśli automatyczne pobieranie NDK nie działa, użyj Android CLI:

```sh
android --no-metrics sdk install ndk/28.2.13676358
android --no-metrics sdk install platforms/android-36
```

## Ekran statystyk (#16)

Zakładka „Statystyki” pokazuje liczbę podróży, odwiedzonych państw, miejsc i łączny
dystans oraz zestawienie samochód/samolot/pociąg/pozostałe. Wartości pochodzą
wyłącznie z autoryzowanego `GET /api/trips/statistics`, opcjonalnie `?year=2026`.
Kontrakt sprawdzono na backendowym `feat/9-travel-statistics` (`5fb2b85`).

```json
{
  "year": 2026,
  "tripCount": 3,
  "visitedCountryCount": 2,
  "placeCount": 8,
  "totalDistanceKilometers": 150.25,
  "distanceByTransportKilometers": {"car": 100, "plane": 0, "train": 30.25, "other": 20}
}
```

- „Cała historia” pomija parametr `year`; wybór roku wysyła jego wartość. Dynamiczne
  lata pochodzą wyłącznie z dat podsumowań podróży, pobranych z wszystkich stron
  `GET /api/trips?page=N&pageSize=100&sortBy=createdat&sortDirection=desc`.
  Wspólny helper `availableTripYears` obsługuje mapę i statystyki: zakres obejmuje
  wszystkie lata między datami, jedna data określa rok, brak dat nie dodaje roku.
  Nie pobieramy szczegółów ani geometrii do statystyk. Błąd listy lat nie ukrywa
  poprawnego wyniku statystyk dla całej historii.
- Liczniki i dystanse nigdy nie są obliczane z podróży w aplikacji ani uzgadniane
  przez sumowanie transportu. Model sprawdza typy, kompletność, nieujemne i skończone
  liczby oraz zgodność roku odpowiedzi. Kilometry są już w API; interfejs wyłącznie
  formatuje je z polskim separatorem i do jednego miejsca po przecinku.
- Według kontraktu backendu kraj wyłącznie tranzytowy nie zwiększa liczby odwiedzin,
  a miejsca oznaczają zapisane punkty, również powtórne wizyty. Pozostałe kilometry
  obejmują pozostałe/nieznane środki transportu i nieprzypisany dystans starszych
  rekordów. Podróż wieloletnia jest w całości uwzględniana w każdym pasującym roku.
- Wyniki zakresów są przechowywane w pamięci bieżącej sesji. Zmiana filtra korzysta
  z gotowej odpowiedzi API albo pobiera nową; wybór nowego roku ukrywa wartości
  poprzedniego zakresu do czasu uzyskania poprawnej odpowiedzi. Odświeżenie przyciskiem
  lub gestem pobiera aktualne dane i lata. Błąd odświeżenia tego samego zakresu może
  zachować jawnie oznaczony ostatni poprawny wynik. Brak danych pokazuje zera z API;
  błąd nie jest zamieniany na fikcyjne zera.
- Udane tworzenie/edycja/usunięcie podróży unieważnia cache. Nieaktywna zakładka
  odświeża się po otwarciu; w aktywnej odświeżenie następuje od razu. Wylogowanie
  i nowe konto czyszczą dane, a odnowienie JWT zachowuje cache. Zmiana zakresu,
  zamknięcie i zmiana konta anulują zapytania; późne odpowiedzi są ignorowane.
- „Zobacz listę” przekazuje wybrany rok do istniejącej mapy, wybierając podróże
  lub warstwę krajów. Jeśli rok zniknął z aktualnych danych mapy, widok wraca do
  Wszystkie. Nie dodano nowych ekranów ani przeliczania statystyk po stronie mapy.
- Układ oparto na [makiecie 2:4533](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-4533),
  z istniejącym nagłówkiem, dolnym paskiem, motywem i ikoną kraju. Natywne widgety
  dostosowują wysokość kafelków i liczbę kolumn transportu do szerokości/tekstu.
  Dodano sześć małych eksportów SVG z Figmy; świetlik i punkt mają również PNG
  renderowane z oryginalnych SVG w skali 3×, ponieważ ich filtry nie są obsługiwane
  przez flutter_svg. Nie dodano bibliotek ani płatnych usług.

Nie ma nowej konfiguracji klienta. Serwer wskazany przez `API_BASE_URL` musi mieć
wdrożony backendowy Issue #9; sama obecność jego brancha na dysku nie aktualizuje
działającej instancji. Podczas pracy lokalny Swagger na porcie 5140 nie zawierał
tego endpointu. Taki serwer daje czytelny błąd i możliwość ponowienia zamiast zer.
Backend pozostawiono bez zmian.

Ręcznie na Samsungu po uruchomieniu backendu #9: porównaj kafelki z odpowiedzią
API dla Całej historii i różnych lat, również podróży wieloletniej i bez dat.
Sprawdź oba przyciski mapy, powrót do statystyk, odświeżanie po dodaniu/edycji/
usunięciu testowej podróży, brak sieci/ponowienie, duży tekst i długie wartości.
iOS wymaga osobnego sprawdzenia na macOS.

Weryfikacja 2026-12-19: **294 testy** pełnego zestawu przeszły; po końcowym dopracowaniu
układu i regresji usuniętego roku ponownie przeszło **10 testów ekranu**. Formatowanie
113 plików i `flutter analyze --no-pub` poprawne. Testy obejmują kontrakt i JWT,
pełne stronicowanie lat (205 podróży), brak lokalnego przeliczania, cache zakresów,
zmianę konta, późne odpowiedzi, CRUD i nieaktywną zakładkę, błędy API, filtrowanie,
nawigację na mapę oraz mały ekran z dużym tekstem. Podgląd wyglądu z lokalnymi fontami
i fixture API sprawdzono względem Figmy; nie są to rzeczywiste statystyki użytkownika.

Końcowy APK debug ARM64 zbudowano i zainstalowano na Samsungu SM-S916B przez
`adb install -r`, bez usuwania danych. Aktualizacja: **2026-12-19 00:30:37**, pierwsza
instalacja bez zmian: `2026-12-14 16:01:22`; uruchomienie poprawne. Na telefonie
potwierdzono ekran, listę lat i obsługę niedostępnego endpointu/ponowienia. Działające
API nadal nie udostępniało #9, więc weryfikacja realnych liczników i transportu na
telefonie pozostaje po uruchomieniu odpowiedniego backendu. Nie uruchamiano Android
Studio ani emulatora i nie modyfikowano backendu.

## Warstwa odwiedzonych państw (#15)

W zakładce mapy wybierz „odwiedzone kraje”. Pomarańczowe wypełnienie oznacza kraj odwiedzony, niebieskie — wyłącznie tranzytowy, a pozostałe kraje zachowują ciemny podkład. Przycisk `?` otwiera legendę. Panel pokazuje kraje, ich status i lata wynikające z zakresów dat wybranych podróży; nie są to dokładne daty odwiedzin poszczególnych państw. Układ oparto na [makiecie państw 2:2113](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2113) i [legendzie 2:2273](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2273), z istniejącymi komponentami i lokalnymi SVG.

- Źródłem statusów jest wyłącznie `GlobalMapSelection.countries`, z danych `GET /api/trips/{tripId}` (`countryCode`, `countryName`, `isTransitOnly`). Kontrakt i przypisania ISO sprawdzono w backendowym `ksulkowski/feat/8-routing-country-detection` (`71dcd22`). Gdy kraj występuje jako odwiedzony i tranzytowy, wygrywa odwiedzony. Mobilka nie wykrywa krajów z punktów ani geometrii i nie dopisuje krajów przelotu.
- Wspólny filtr roku i cache z #14 aktualizują także kolorowanie po zmianach podróży. Przełączanie warstw i lat nie wysyła dodatkowych żądań API. Podróż przecinająca dwa lata dostarcza kraje do obu lat, a rekord bez dat tylko do „Wszystkie”. Odpowiedź backendu nie podaje daty przekroczenia granicy, więc filtr działa na poziomie całej podróży.
- Granice są lokalnym zasobem `assets/maps/countries.geojson.gz`: **Natural Earth 5.1.2**, Admin 0, 1:10 mln, WGS84, [domena publiczna](https://www.naturalearthdata.com/about/terms-of-use/). Zachowano wszystkie **251 obiektów i 239 kodów** oraz mapowanie terytoriów backendu. Uproszczenie 0,01° z zachowaniem topologii pojedynczych obiektów, redukcja właściwości i gzip zmniejszyły plik z **4 439 192 do 1 612 351 bajtów**. Przy dużym zoomie granice mogą różnić się od podkładu lub mieć drobne szczeliny; nie służą do wykrywania krajów. Pochodzenie, sumy SHA256 i odtworzenie opisano w [NOTICE](assets/maps/NOTICE.md) oraz `scripts/build-country-boundaries.py`.
- Granice są wczytywane przy pierwszym wyborze warstwy, dekompresowane i sprawdzane poza wątkiem interfejsu, a następnie współdzielone w pamięci. Do źródła MapLibre trafiają tylko obiekty krajów otrzymanych z API. Błąd lokalnego zasobu pozwala ponowić odczyt bez pobierania podróży; nieznany kod pozostaje na liście z ostrzeżeniem o braku granic. Obsłużono również pusty wybór i późne odpowiedzi po zamknięciu ekranu.
- MapLibre zmienia źródło/warstwy na tej samej natywnej mapie. Zmiana „podróże / odwiedzone kraje” nie dopasowuje kamery ani nie przeładowuje stylu, więc zachowuje pozycję i zoom. Zmiana roku lub danych podróży nadal dopasowuje widok zgodnie z #14. Pozostawiono widoczne atrybucje OpenFreeMap/OpenMapTiles/OpenStreetMap, Geoapify i Natural Earth oraz pełne odnośniki w oknie źródeł.
- Nie dodano usług, kluczy ani zależności Fluttera. Shapely 2.1.2 jest potrzebny wyłącznie do odtworzenia zasobu narzędziem Python; nie jest częścią aplikacji. Backend pozostaje bez zmian.

Weryfikacja 2026-12-18: **270 testów** przeszło, po końcowym uproszczeniu opisów legendy ponownie przeszło **16 testów UI**, `flutter analyze --no-pub` bez uwag, formatowanie 105 plików. Nowe testy sprawdzają rzeczywisty zasób i jego odczyt przez isolate/cache, ISO, wyspy i wiele obiektów tego samego kraju, wadliwe dane, statusy i lata, brak dodatkowych żądań, zachowanie powierzchni mapy, brak danych/granic, ponowienie, usunięcie ostatniej podróży, zamknięcie podczas ładowania oraz mały ekran z dużym tekstem. Natywny renderer jest zastępowany w testach widgetowych; rzeczywistych podróży w bazie nie zmieniano.

APK debug ARM64 zbudowano i zainstalowano na Samsungu SM-S916B przez `adb install -r`, bez usuwania danych. Pierwsza instalacja pozostała `2026-12-14 16:01:22`; uruchomienie zwróciło `Status: ok`, ustawiono `adb reverse tcp:5140 tcp:5140`. Na odblokowanym telefonie potwierdzono natywne wypełnienia odwiedzonych państw (m.in. Niemcy i Francja), tranzytowych (Belgia i Luksemburg), brak tras/punktów na warstwie państw, zachowanie kamery po ręcznym zoomie i przesunięciu oraz przełączenie Wszystkie → 2027 (Polska). Sprawdzono legendę i lokalne ikony. Nie uruchamiano Android Studio ani emulatora.

Ręcznie na Samsungu: przesuń i przybliż mapę, kilkukrotnie przełącz warstwy i porównaj pozycję/zoom. Sprawdź kolory odwiedzin i tranzytu, legendę, listę krajów i filtr Wszystkie/rok, także dla podróży obejmującej dwa lata. Na danych testowych sprawdź odświeżenie po zmianie/usunięciu podróży, brak krajów, brak sieci oraz atrybucje. Małe terytoria wymagają dużego przybliżenia; podkład wymaga internetu. iOS wymaga osobnego sprawdzenia na macOS.

## Globalna mapa użytkownika (#14)

Zakładka mapy pokazuje zapisane trasy i punkty wszystkich podróży. Współdzielony `RouteMap` wykorzystuje dotychczasowe MapLibre/OpenFreeMap, kolory transportu, gesty, dopasowanie i obsługę błędów. Zmiana filtra aktualizuje źródła GeoJSON bez ponownego tworzenia natywnej mapy. Przesuwany panel listy zmienia dostępny obszar mapy; pomoc zawiera legendę. Układ i dwie małe ikony pochodzą z [makiety 2:2391](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2391). Karty podróży są współdzielone z Dashboardem i otwierają istniejące szczegóły.

- Kontrakt potwierdzono na backendowym `ksulkowski/feat/8-routing-country-detection` (`71dcd22`). Autoryzowane `GET /api/trips?page=N&pageSize=100&sortBy=createdat&sortDirection=desc` jest pobierane do końca stronicowania. Lista nie zawiera geometrii: szczegóły pobiera `GET /api/trips/{tripId}`, maksymalnie trzema równoczesnymi żądaniami. Nie zmieniono backendu ani kontraktów.
- Dynamiczne lata wynikają z dat podróży. Zakres obejmujący kilka lat pojawia się w każdym z nich; jedna dostępna data określa rok. Rekordy bez dat są widoczne wyłącznie przy „Wszystkie”. Zmiana roku korzysta z danych w pamięci, bez żądań API.
- Cache szczegółów porównuje `updatedAt`; brak wersji wymusza ponowne pobranie przy odświeżaniu. Udane tworzenie, edycja i usuwanie unieważniają dane mapy, a edycja usuwa także cache zmienionego ID. Nieaktywna zakładka odświeża się po otwarciu. Odnowienie JWT zachowuje cache; wylogowanie lub nowe logowanie usuwa dane poprzedniej sesji. Zmiany z innego urządzenia wymagają przycisku odświeżenia.
- Snapshot jest publikowany dopiero po pobraniu całej spójnej listy i szczegółów. Błąd pozostawia poprzedni kompletny widok z komunikatem i możliwością ponowienia. Żądania są anulowane po zamknięciu, zmianie konta lub unieważnieniu danych; późne odpowiedzi są ignorowane. Obsłużono ładowanie, postęp, pustą listę i brak wyników roku.
- Mobilka zachowuje geometrię otrzymaną z API; nie geokoduje, nie wyznacza tras i nie przelicza dystansów. Identyfikatory feature'ów zawierają ID podróży oraz punktu lub odcinka, więc powtarzające się nazwy i współrzędne pozostają odrębnymi punktami. Brak lub błędna geometria nie ukrywa poprawnych punktów, a panel pokazuje ostrzeżenie.
- Atrybucje dostawców są stale widoczne nad panelem; ich przycisk otwiera pełne odnośniki MapLibre/OpenFreeMap, OpenMapTiles, OpenStreetMap, Geoapify i Natural Earth. Pozostawiono natywną atrybucję SDK. Cache danych podróży jest odrębny od cache kafelków SDK; nie dodano pobierania map offline. Obowiązują opisane w #13 ograniczenia obsługi błędów pojedynczych kafelków.
- Model wyboru udostępnia scalone kraje ISO z rozróżnieniem odwiedzone/tranzytowe, wykorzystane przez warstwę państw dodaną w #15. Brak nowych zależności, kluczy API lub ustawień środowiska.

Weryfikacja 2026-12-18: pełny zestaw **259 testów** przeszedł, a po końcowym dopracowaniu panelu i ikon ponownie przeszło **9 testów ekranu mapy**. Testy obejmują stronicowanie 205 rekordów, limit trzech żądań, cache i lata, zakresy między latami, identyczne punkty, błędy i anulowanie, zmianę konta, CRUD oraz nieaktywną zakładkę. Widgety sprawdzają zachowanie powierzchni mapy podczas filtrowania, panel, atrybucję, nawigację, mały ekran i duży tekst. Natywny renderer jest zastępowany w testach; testy nie zmieniają rzeczywistych podróży. `flutter analyze --no-pub` bez uwag; sformatowano 101 plików.

APK debug ARM64 zbudowano i zainstalowano na Samsungu SM-S916B przez `adb install -r`; uruchomienie zwróciło `Status: ok`. Aktualizacja: `2026-12-18 19:31:18`, pierwsza instalacja bez zmian: `2026-12-14 16:01:22`. Dane aplikacji zachowano, ustawiono USB `adb reverse tcp:5140 tcp:5140`. Telefon był zablokowany, więc ręczna weryfikacja natywnej mapy wymaga odblokowania urządzenia.

Ręcznie: otwórz zakładkę mapy i sprawdź wszystkie trasy, numery punktów, kolory, legendę, gesty i dopasowanie podczas przesuwania panelu. Przełącz „Wszystkie”/rok, także dla podróży obejmującej dwa lata. Otwórz szczegóły z karty. Sprawdź odświeżanie po dodaniu, edycji i usunięciu testowej podróży, brak sieci/ponowienie, pustą listę oraz odnośniki atrybucji przy zwiniętym panelu. Podkład wymaga internetu na telefonie, a API uruchomionego backendu. iOS wymaga osobnego sprawdzenia na macOS.

## Edycja zapisanej podróży (#11)

Wybierz „edytuj podróż” z menu Dashboardu albo przycisk edycji w szczegółach. Trasa `/trips/:tripId/edit` pobiera aktualne `TripDetails` przez GET i przekazuje je do wspólnego formularza `CreateTripPage(editingTrip: ...)`. Formularz ma te same dwa kroki, komponenty i lokalne zasoby co tworzenie: informacje podstawowe → punkty i transport. Nie dodano bibliotek ani ustawień API.

- Edytowalne są nazwa, opis, daty, miejscowości z autouzupełnianiem, transport i kolejność punktów. Po zmianie punktów/transportu poprzedni podgląd jest unieważniany. Dla niepustej trasy wymagane są minimum dwa wybrane punkty, aktywny transport każdego odcinka oraz nowe obliczenie podglądu przed zapisem. Mapa podglądu pozostaje dostępna w kreatorze etapów.
- Zapis to autoryzowane `PUT /api/trips/{tripId}` z pełną zawartością formularza. `TripDraft.fromDetails` i `TripStopDraft.original` zachowują ID istniejących punktów oraz ich opisy, daty przyjazdu/wyjazdu i niezmienione lokalizacje. Dane te pozostają przypisane do punktu także po zmianie kolejności, transportu lub miejscowości. Usunięty punkt znika z tablicy, a nowy nie otrzymuje wymyślonego ID — nadaje je backend. Kolejność tablicy określa nowy `orderIndex`.
- Nie wysyłamy klientowych dystansów, czasu, geometrii ani listy krajów. Backend ponownie wylicza je z punktów i transportu; `createdAt`/`updatedAt` również należą do serwera. Zachowane pola punktu trafiają do DTO wejściowego, a dane wyliczane zawsze pochodzą z API. Transport punktu opisuje odcinek od poprzedniego punktu, więc pierwszy punkt ma `transportModeId: null`.
- Kontrakt potwierdzono w `UpdateTripDto`, `TripStopInputDto`, `TripsController.UpdateTrip` i `TripService.UpdateTripAsync` backendowego `ksulkowski/feat/8-routing-country-detection` (`71dcd22`). PUT zwraca HTTP 200 ze szczegółami, zastępuje punkty i kraje w transakcji oraz zachowuje poprawne ID należące do tej podróży. Nie należy traktować go jako PATCH ani wysyłać samej zmienionej nazwy. Backend nie był modyfikowany.
- Starszy rekord może zachować brak obu dat, jedną datę albo pustą listę punktów. Formularz nie dopisuje daty dzisiejszej ani pustych punktów. „Wyczyść daty” wysyła jawne null. Gdy punktów nie ma, można zapisać same informacje bez żądania podglądu; jeden punkt wymaga uzupełnienia trasy. Tworzenie nowych podróży zachowuje dotychczasowe wymagania dat i minimum dwóch punktów.
- Środki transportu pochodzą z aktualnego słownika API; niedostępny zapisany transport wymaga ponownego wyboru. Niepełna trasa lub brak przeliczenia blokują PUT. Błąd pobierania nie otwiera pustego formularza; 404 ma osobny komunikat. Błąd zapisu zachowuje dane i umożliwia świadome ponowienie, bez automatycznych powtórek PUT.
- Podczas zapisu formularz blokuje kolejne wysłanie, anulowanie i Wstecz. Przejście między krokami zachowuje wpisane dane. Anulowanie nie wysyła PUT. Zamknięcie ekranu lub zmiana ID anuluje oczekujące pobieranie; jego późna odpowiedź nie nadpisuje formularza.
- Po sukcesie Dashboard odświeża listę, a szczegóły pobierają aktualną odpowiedź serwera. Informacja o zapisie wraca także ze szczegółów do Dashboardu przy użyciu Androidowego Wstecz. Nie dodano globalnej mapy ani innych operacji zarządzania podróżami.
- [Makieta edycji 2:2772](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2772) została dostosowana do uzgodnionego, istniejącego formularza dwukrokowego. Kraje są wyznaczane z punktów zamiast ręcznego pola kraju docelowego, a limit opisu wynosi 2000 znaków zgodnie z API zamiast makietowych 130. Style pól, kalendarz, ikony, dolny pasek i zasoby pozostają wspólne z tworzeniem.

Testy bez emulatora sprawdzają pełny PUT i JWT, ID oraz metadane po zmianie miejsc/reorder/usuwaniu/dodawaniu, brak pól wyliczanych, nieaktywny transport, nullable i częściowe daty, walidację, timeouty, błędy i anulowanie żądań. Testy widgetowe obejmują wypełnienie formularza, podgląd przed zapisem, wspólny kalendarz, anulowanie, ponowienie, blokady podczas PUT, późne odpowiedzi, odświeżanie obu ekranów, Androidowe Wstecz oraz mały ekran z klawiaturą i dużym tekstem. Adapter API nie zmienia danych lokalnego backendu.

Weryfikacja 2026-12-18: 235 testów przeszło, `flutter analyze --no-pub` bez uwag, formatowanie 94 plików bez zmian. APK debug ARM64 zbudowano i zainstalowano na Samsungu SM-S916B przez `adb install -r`; uruchomienie Status: ok. Aktualizacja: `2026-12-18 18:40:03`, pierwsza instalacja bez zmian: `2026-12-14 16:01:22`. Nie czyszczono danych aplikacji. Telefon miał aktywną blokadę ekranu, dlatego ręczna weryfikacja formularza na urządzeniu pozostaje do wykonania po odblokowaniu. Zapis testowano przez adapter API; rzeczywistych podróży nie zmieniano.

Test ręczny na Samsungu: otwórz istniejącą podróż do edycji z Dashboardu i ze szczegółów. Sprawdź wypełnienie pól i dat, przejdź do punktów, zmień kolejność/miejscowość/transport, przelicz i obejrzyj trasę. Zapisz i sprawdź odświeżenie szczegółów oraz listy po Wstecz. Osobno anuluj zmiany i upewnij się, że nie zostały zapisane. Sprawdź starszy rekord bez punktów/dat, „Wyczyść daty”, brak sieci i ponowienie oraz przewijanie z klawiaturą. Przy zmianie danych API po otwarciu formularza PUT wysyła jego pełny snapshot; backend nie udostępnia wersjonowania/ETag. iOS wymaga osobnego sprawdzenia na macOS.

## Szczegóły podróży (#12)

Dotknięcie podróży na liście Dashboardu lub wybranie szczegółów świetlika otwiera ekran `/trips/:tripId`. Dane pobiera autoryzowane `GET /api/trips/{tripId}` przez istniejący klient JWT. Powrót zachowuje stan Dashboardu; wejście bez historii nawigacji pozwala wrócić na Start. Nie dodano zależności ani konfiguracji API.

- Ekran pokazuje nazwę, opis, daty, kraje odwiedzone, uporządkowane punkty, ikony ośmiu środków transportu, dystanse odcinków i dystans całkowity. Transport i dystans punktu opisują **odcinek od poprzedniego punktu**, więc pierwszy punkt nie ma odcinka przyjazdowego. Nazwy i pełne lokalizacje nie są deduplikowane.
- Zapisana geometria trafia do istniejącego `RouteMap` z MapLibre/OpenFreeMap. Szczegóły nie wywołują geokodowania ani `route-preview`, nie przeliczają dystansów i nie zapisują podróży. Mapa zachowuje legendę, numery punktów, gesty, dopasowanie i wymagane atrybucje. Przycisk pomocy wyjaśnia ich działanie.
- `TripDetails`, `TripStopDetails` i `TripCountryDetails` w `lib/features/home/data/trip_details.dart` zachowują dane do przyszłej edycji: identyfikatory punktów, kolejność, lokalizacje i współrzędne, `externalPlaceId`, kraj, daty przyjazdu/wyjazdu, identyfikator/kod/nazwę transportu, metryki, daty utworzenia/zmiany i geometrię. Lista jest niemutowalna, punkty sortowane po `orderIndex`, a format dat podróży współdzielony z Dashboardem. Model jest wykorzystywany przez edytor dodany w #11.
- Kontrakt sprawdzono w `TripDetailsDto`, `TripStopDto` i `FetchTripDetailsAsync` backendowego brancha `ksulkowski/feat/8-routing-country-detection` (`71dcd22`). GET zwraca obiekt szczegółów bez dodatkowej koperty, `stops` i `countries` jako listy, `routeGeometry` jako nullable JSON-string FeatureCollection, współrzędne WGS84 `[longitude, latitude]`, nullable daty i metryki oraz `routingAttribution`. Parser geometrii jest wspólny z podglądem trasy. Odczyt jest ograniczony do właściciela; brak lub cudza podróż zwraca 404.
- Ładowanie, brak podróży (404), odmowa dostępu (403), timeout, limit zapytań i błąd serwera mają odrębne komunikaty; błędy przejściowe można ponowić. Nieprawidłowy identyfikator nie wysyła żądania, a odpowiedź z innym ID jest odrzucana. Zmiana ID i zamknięcie ekranu anulują żądanie; stare odpowiedzi nie zmieniają widoku.
- Starsze podróże bez punktów, opisu, dat, dystansu lub geometrii pozostają dostępne z komunikatami zastępczymi. Błędna geometria jest izolowana: opis i oś czasu nadal się wyświetlają. Niepoprawne metadane lub współrzędne dają błąd odpowiedzi API.
- Układ oparto na [makiecie 2:2542](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2542), z istniejącymi fontami, świetlikiem, poświatą punktów i ikonami transportu. Mapa jest dynamiczna; długość osi czasu wynika z API. Przycisk edycji został podłączony w #11; przycisk usuwania pozostaje poza zakresem tych ekranów.

Testy bez emulatora obejmują kontrakt i JWT, nullable pola, identyczne nazwy, kolejność i transport punktu docelowego, geometrię, błędy/ponowienie, stare odpowiedzi, zamknięcie ekranu, Dashboard → szczegóły → Wstecz, pomoc, osiem ikon oraz mały ekran z podwójnym tekstem. Natywna powierzchnia mapy jest zastąpiona w testach widgetowych. Konto API użyte w skrypcie kontraktu nie miało podróży. Na Samsungu istniejąca sesja użytkownika pozwoliła dodatkowo potwierdzić rzeczywiste pobranie szczegółów, natywne renderowanie drogi/lotu/kolei, kartę opisu, oś czasu, dystanse i powrót na Dashboard. Nie tworzono ani nie zmieniano danych w bazie.

Weryfikacja 2026-12-18: pełny zestaw 215 testów przeszedł, a po poprawce symbolu pomocy ponownie przeszło 7 testów ekranu. `flutter analyze --no-pub` bez uwag; formatowanie 91 plików bez zmian.

Końcowy APK debug ARM64 zbudowano i zainstalowano na Samsungu SM-S916B przez `adb install -r`; uruchomienie poprawne. Aktualizacja: `2026-12-18 18:09:30`, pierwsza instalacja bez zmian: `2026-12-14 16:01:22`. Dane i sesja pozostały zachowane, USB do API korzysta z `adb reverse tcp:5140 tcp:5140`.

Test ręczny na Samsungu: otwórz istniejącą podróż z listy i ze świetlika, porównaj nazwę/opis/daty oraz dystanse z zapisanymi danymi. Sprawdź mapę, legendę i kolejność punktów, przewiń długie nazwy, użyj pomocy i wróć na Dashboard. Sprawdź podróż bez punktów oraz błąd sieci i ponowienie; po zamknięciu ekranu oczekująca odpowiedź nie powinna otworzyć go ponownie. Zweryfikuj obrót telefonu, duży tekst, gesty i renderowanie natywnej mapy. Backend pozostaje bez zmian; iOS wymaga osobnego sprawdzenia na macOS.

## Mapa podglądu trasy (#13)

Po obliczeniu trasy w kreatorze wybierz „POKAŻ MAPĘ”. Powrót zachowuje punkty, transport i wynik podglądu; zapis używa dotychczasowego kontraktu. Współdzielony `RouteMap` w `lib/shared/maps/` przyjmuje niezależne od formularza `RouteMapData`, dzięki czemu kolejne ekrany mogą wykorzystać ten sam komponent. Pełne szczegóły podróży, globalna mapa i warstwa państw pozostają poza tym zadaniem.

- Renderer: [maplibre_gl 0.28.1](https://pub.dev/packages/maplibre_gl), licencja BSD-3-Clause; natywne MapLibre, bez WebView. [OpenFreeMap](https://openfreemap.org/quick_start/) udostępnia styl `https://tiles.openfreemap.org/styles/dark`, kafelki, fonty i ikony bez konta, klucza API i płatnej subskrypcji. Publiczna usługa działa zgodnie z jej [warunkami](https://openfreemap.org/tos/), bez gwarancji dostępności. Nie dodano własnej infrastruktury ani uprawnień lokalizacji.
- Zachowano natywną atrybucję oraz widoczne odnośniki OpenFreeMap, OpenMapTiles i OpenStreetMap; pod mapą pozostają również Geoapify i Natural Earth dla danych trasy. Nie usuwaj ich przy ponownym użyciu komponentu. JWT Firefly nie trafia do dostawcy mapy; osobny klient pobiera styl z publicznego HTTPS.
- Kontrakt sprawdzono na backendowym `ksulkowski/feat/8-routing-country-detection` (`71dcd22`). `POST /api/trips/route-preview` zwraca `routeGeometry` jako zakodowany JSON FeatureCollection, a `legs[].geometry` jako obiekt GeoJSON MultiLineString. Parser przyjmuje także obiekt FeatureCollection i LineString oraz brak geometrii w starszej odpowiedzi. Każdy feature ma `fromStopIndex`, `toStopIndex`, `transportModeCode`; współrzędne są w kolejności `[longitude, latitude]` (WGS84). Przy braku pola zbiorczego wykorzystywana jest geometria odcinków. Błędne współrzędne/indeksy i zbyt duże geometrie są odrzucane jako błędna odpowiedź API.
- Mobilka rysuje otrzymane wierzchołki: drogi samochodowe, łuki lotów i uproszczone pozostałe odcinki. Nie wyznacza ponownie tras ani dystansów i nie wysyła geometrii podczas zapisu. Granice widoku uwzględniają wszystkie wierzchołki i południk 180°. Punkty mają numery, a osiem rodzajów transportu ma osobne kolory oraz legendę.
- Mapa obsługuje gesty przesuwania i przybliżania, przyciski +/− oraz ponowne dopasowanie. Brak geometrii ma osobny komunikat. Pobieranie stylu ma timeout 10 s, przygotowanie mapy 35 s; błąd pokazuje „Spróbuj ponownie”. Przycisk odświeżenia jest dostępny również po załadowaniu. Późne odpowiedzi po ponowieniu lub zamknięciu ekranu są ignorowane. Plugin nie udostępnia callbacku błędów pojedynczych kafelków: ich cache i ponawianie obsługuje SDK, a przy niepełnym podkładzie można przeładować mapę. Brak pobierania obszarów offline.
- Ciemny komponent, pomarańczowe akcenty i zaokrąglenia oparto na [makiecie mapy 2:2391](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2391) oraz istniejącym motywie. W podglądzie pokazano wyłącznie mapę i dane bieżącej trasy.

Testy bez emulatora obejmują kontrakt geometrii, zachowanie wierzchołków i podziału przy południku 180°, granice widoku, brak danych, ładowanie/błąd/ponowienie/timeout, odrzucanie starych callbacków, usuwanie widgetu, duży tekst oraz powrót do formularza i zapis. Testy widgetowe zastępują natywną powierzchnię mapy; nie weryfikują renderowania GPU ani gestów SDK.

Weryfikacja 2026-12-18: 196 testów przeszło, `flutter analyze --no-pub` bez uwag, formatowanie 85 plików bez zmian. Rzeczywisty podgląd Wrocław–Legnica zwrócił 85 174 m i 1362 wierzchołki samochodowe oraz 62 592 m i 3 wierzchołki łuku lotu. Sprawdzenie API nie zapisywało podróży.

APK debug ARM64 zbudowano poprawnie i zaktualizowano na Samsungu SM-S916B przez `adb install -r`; aplikacja uruchomiła się poprawnie. Data pierwszej instalacji pozostała `2026-12-14 16:01:22`, a aktualizacji zmieniła się na `2026-12-18 17:21:56`. Skonfigurowano `adb reverse tcp:5140 tcp:5140`; nie czyszczono danych aplikacji.

Ręcznie na Samsungu: utwórz co najmniej trzy punkty i wybierz różne środki transportu, oblicz trasę, otwórz mapę. Sprawdź przebieg drogi, łuk dłuższego lotu, numery punktów, kolory/legendę, przesuwanie, zoom i dopasowanie. Wróć, zmień kolejność/punkty, ponownie oblicz i zapisz podróż. Sprawdź brak internetu, ponowienie po odzyskaniu sieci, odnośniki atrybucji, obrót telefonu i powiększony tekst. Podkład wymaga dostępu telefonu do internetu niezależnie od USB do API. iOS 15.5+ wymaga osobnego builda i sprawdzenia na macOS.

## Uruchomienie na Androidzie

W katalogu repozytorium:

```sh
flutter pub get
flutter build apk --debug
flutter emulators --launch Pixel_8
flutter devices
flutter run -d emulator-5554
```

`Pixel_8` to nazwa urządzenia z `flutter emulators`, a `emulator-5554` to identyfikator z `flutter devices`. Podmień je, jeśli u Ciebie są inne. Emulator można też uruchomić przez Device Manager w Android Studio.

Po uruchomieniu emulatora poczekaj na ekran główny Androida i ponownie wykonaj `flutter devices`. Uruchom aplikację dopiero wtedy, gdy emulator pojawi się na liście połączonych urządzeń bez komunikatu `offline`.

Jeśli pozostaje `offline`, zamknij emulator i w Android Studio → Device Manager wybierz przy Pixelu 8 opcję Cold Boot. Potem ponownie sprawdź `flutter devices` i wykonaj `flutter run -d emulator-5554`. Cold Boot uruchamia Androida bez odtwarzania zapisanego stanu; nie wymaga czyszczenia danych urządzenia.

Pierwsze budowanie może potrwać kilka minut. Przy 16 GB RAM warto zakończyć je przed uruchomieniem emulatora i zamknąć zbędne programy. Gradle ma limit 3 GB pamięci i dwóch workerów.

Aplikacja otwiera Splash Screen i odczytuje sesję z bezpiecznego magazynu. Aktywna sesja prowadzi do Startu (Dashboard), a brak sesji do trzech przewijanych slajdów Onboardingu. Przyciski „POMIŃ”, „ROZPOCZNIJ”, „Zaloguj się” i „Zarejestruj się” otwierają istniejące formularze. Logowanie, rejestracja i odzyskiwanie hasła wymagają działającego backendu. Google jest osobnym zadaniem.

## Logowanie i rejestracja

- Logowanie wysyła `POST authentication/login` z polami `identifier` (adres e-mail) i `password`. Odpowiedź `token` / `refreshToken` trafia do istniejącego bezpiecznego magazynu przez `SessionController`, po czym router otwiera Start.
- Rejestracja wysyła `POST authentication/register` z polami `email`, `username`, `password`. Powtórzenie hasła jest sprawdzane lokalnie. Sukces HTTP 200 bez treści pokazuje komunikat i przycisk przejścia do logowania; nie tworzy sesji.
- Zgodnie z aktualnym `AuthService.RegisterAsync` backend ustawia `EmailConfirmed = true` i nie wysyła maila aktywacyjnego. Mobilka nie wymaga kodu/linku i nie wywołuje nieistniejącego endpointu potwierdzania. Jeśli logowanie zwróci komunikat o nieaktywowanym koncie, zostanie on pokazany użytkownikowi. Źródło: [AuthService](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/main/Firefly.Api/Services/Auth/AuthService.cs).
- Nazwa użytkownika: 3–50 znaków, litery ASCII, cyfry i `-._@+`. Hasło rejestracji: minimum 8 znaków, mała i wielka litera ASCII, cyfra i znak specjalny. Reguły odpowiadają `RegisterDto`, konfiguracji backendu i domyślnym [opcjom ASP.NET Identity](https://learn.microsoft.com/en-us/dotnet/api/microsoft.aspnetcore.identity.passwordoptions). Hasło logowania sprawdzamy tylko pod kątem niepustej wartości; jego poprawność ocenia API.
- Formularze pokazują błędy walidacji, ProblemDetails API, brak połączenia, limit prób i niedostępność serwera. Podczas wysyłania przyciski i pola są blokowane. Hasła i tokeny nie są logowane.
- Widoki korzystają z lokalnych fontów i dekoracji nagłówka z Figmy. Pola i przyciski mają obszary dotyku co najmniej 48 px oraz przewijanie dla klawiatury i większego tekstu. Przycisk Google z makiety pominięto zgodnie z zakresem #4.

Test ręczny z backendem: zarejestruj unikalny e-mail i nazwę, sprawdź komunikat sukcesu, przejdź do logowania i zaloguj się. Powinien otworzyć się Start. Sprawdź również zajętą nazwę/e-mail, niezgodne hasła, błędne logowanie i brak sieci.

## Tworzenie podróży (#9)

„DODAJ ŚWIETLIKA” otwiera właściwy formularz pod `/trips/new`. Nazwa jest wymagana (do 150 jednostek UTF-16 zgodnie z walidacją .NET), opis opcjonalny (do 2000). Tekst jest przycinany na brzegach, a pusty opis wysyłany jako `null`. Formularz wymaga daty lub zakresu dat zgodnie z wymaganiami projektu: wybierz oba końce zakresu, dla podróży jednodniowej ten sam dzień dwukrotnie. Nie ograniczamy dat do przeszłości; dozwolone są lata 1–9999 oraz równy początek i koniec.

Podstawowe pola pochodzą z #9; zapis bez punktów był integracją przejściową. Od #10 formularz przechodzi przez kreator opisany poniżej i wymaga kompletnych punktów oraz transportu. Backend zachowuje zgodność ze starszymi klientami wysyłającymi `stops: []`.

- Wybrany dzień jest kodowany jako północ UTC, np. `2026-03-29T00:00:00.000Z`, przez `DateTime.utc(year,month,day)`. Nie przeliczamy lokalnej północy metodą `toUtc()`, dzięki czemu strefa telefonu i zmiana czasu nie przesuwają daty.
- Kalendarz i wpisywanie dat używają polskich lokalizacji już obecnej biblioteki `material_ui`. Nie dodano zależności i nie zmieniono języka innych ekranów. Pola i motyw są współdzielone z aplikacją; pole opisu obsługuje wiele wierszy i pokazuje aktualny limit.
- Po HTTP 201 formularz zwraca wynik `true`, a istniejący Dashboard pobiera listę ponownie. Nie wstawiamy lokalnie przykładowego kafelka. Przy bezpośrednim wejściu w ścieżkę bez historii nawigacji zapis lub anulowanie otwierają Dashboard.
- Podczas zapisu blokowane są pola, kalendarz, przyciski i Wstecz. Kolejne naciśnięcie nie wysyła drugiego żądania. Błąd API zachowuje dane i pokazuje komunikat z możliwością świadomego ponowienia. Żądania są anulowane przy usunięciu widoku. Anulowanie formularza nie tworzy podróży.
- Typowany, niezmienny `TripDraft` przechowuje podstawowe dane oraz punkty. `initialDraft` odtwarza dane kreatora; stan utrzymuje się podczas przechodzenia między jego krokami w tej samej sesji formularza.
- [Makieta](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2917) została odczytana wraz z interakcjami. Limit 130 znaków z makiety zastąpiono aktualnym limitem 2000 z API. Wybór kraju i sekcję etapów pominięto w zakresie #9. Mapa jest lokalną dekoracją z Figmy, a nie interaktywną funkcją mapy. Grafiki są w `assets/trips/`.

Test ręczny na Samsungu: otwórz „DODAJ ŚWIETLIKA”, spróbuj pustej nazwy i braku dat, wybierz ten sam dzień dwukrotnie (także np. 29.03.2026), dodaj opcjonalne notatki, przejdź dalej i uzupełnij punkty oraz transport przed zapisem. Sprawdź automatyczny powrót, nowy kafelek i daty po odświeżeniu/restarcie. Sprawdź anulowanie kalendarza i formularza, błędny zakres przy ręcznym wpisywaniu, brak sieci oraz szybkie wielokrotne naciśnięcie zapisu. Użyj backendu z powyższym kontraktem. Edycja i szczegóły pozostają odrębnymi zadaniami.

## Kreator etapów podróży (#10)

Makieta: [punkty i transport](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2974).
Używamy istniejącego formularza, motywu i dekoracji oraz sześciu lokalnych SVG z makiety.
Dwa kroki rozdzielają podstawowe informacje i punkty; Wstecz (także systemowy)
wraca do pierwszego kroku, zachowując tytuł, daty, opis, punkty i tekst wyszukiwania.
Anulowanie zamyka cały formularz. Szkic nie jest zapisywany trwale po zamknięciu aplikacji.
Kraju docelowego nie wpisujemy ręcznie — backend wylicza kraje z punktów i trasy.

Kontrakty zweryfikowano 2026-12-18 w backendzie
[`ksulkowski/feat/8-routing-country-detection`, `71dcd22`](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/tree/ksulkowski/feat/8-routing-country-detection):

| Operacja względem `/api/` | Użycie |
| --- | --- |
| `GET places/search?query=Ber&limit=5&language=pl` | `places`: nazwa, pełna nazwa, współrzędne, kod/nazwa kraju i opcjonalne `externalPlaceId`. |
| `GET trips/transport-modes` | Aktualne identyfikatory, kody i nazwy transportu z API; brak wpisanych na stałe GUID-ów. |
| `POST trips/route-preview` | `{stops:[...]}`; pokazujemy dystans całkowity, dystanse odcinków i ostrzeżenia. Podgląd nie zapisuje podróży. |
| `POST trips` | Dane pierwszego kroku oraz kompletne `stops`. Sukces odświeża Dashboard. |

- Wymagane 2–50 punktów wybranych z podpowiedzi i transport dla każdego odcinka.
  Współrzędne nie są wyznaczane z samego wpisanego tekstu. Edycja nazwy unieważnia
  wybraną miejscowość i obliczony podgląd.
- Wyszukiwanie startuje od 3 znaków, po 450 ms bez wpisywania; maksymalnie 100 znaków.
  Stare zapytania są anulowane, a spóźnione odpowiedzi ignorowane. Brak wyników,
  błędy API i możliwość jawnego ponowienia są widoczne w formularzu.
- Miejscowości o identycznych nazwach pozostają osobnymi wynikami. Klucze sugestii
  uwzględniają `externalPlaceId`, współrzędne, kod kraju, pełną lokalizację oraz
  numer wystąpienia identycznego wyniku; nie zależą wyłącznie od nazwy ani indeksu listy.
  Pełne `formatted` jest widoczne zarówno na liście, jak i po wyborze miejscowości.
  Lista podpowiedzi przewija się we własnym obszarze (maks. 240 px), także nad klawiaturą.
- Pole zachowuje kontroler i focus podczas zmiany kolejności punktu. Usunięcie pola
  zwalnia kontroler/focus, anuluje debounce i żądanie; spóźniona odpowiedź nie odtwarza usuniętego pola.
- Osobne ikony mają wszystkie aktualne kody transportu backendu:
  `car`, `walk`, `bike`, `bus`, `train`, `plane`, `ferry`, `other`.
  Dodatkowe symbole pochodzą z już używanej lokalnej biblioteki Material, bez nowych zależności.
- Punkty można dodać, usunąć oraz przesunąć w górę/dół przez uchwyt kolejności.
  Zmiana kolejności lub usunięcie resetuje transport tylko dla zmienionych połączeń
  i unieważnia podgląd. Trzeba wybrać transport dla nowych odcinków i obliczyć trasę ponownie.
- Transport jest zapisany przy **punkcie docelowym** odcinka. Pierwszy punkt wysyła
  `transportModeId: null`. Dostępne opcje pochodzą z API, również dodatkowe środki
  poza samochodem, samolotem, pociągiem i innym.
- Backend jest źródłem prawdy: nie przesyłamy obliczonych dystansów, geometrii ani
  krajów. Przy zapisie serwer ponownie liczy trasę. Wizualizacja mapy jest osobnym zadaniem.
- Przed zapisem wymagany jest poprawny podgląd. Zmiana dowolnego punktu/transportu
  anuluje oczekujące obliczenia. Błędy i timeouty nie kasują danych, a POST nie jest
  automatycznie ponawiany poza istniejącą obsługą odnowienia sesji po 401.
- Przy wyszukiwaniu i podglądzie są widoczne linki **Powered by Geoapify**,
  **© OpenStreetMap contributors** oraz **Made with Natural Earth**. `url_launcher`
  służy wyłącznie do otwierania tych stałych HTTPS linków w przeglądarce; JWT nie jest tam wysyłany.

API musi udostępniać powyższy branch backendu lub zawierające go wdrożenie.
Darmowy klucz Geoapify konfiguruje się **na backendzie**, np. `Routing__ApiKey`,
nie w aplikacji mobilnej. Bez niego wyszukiwanie i trasy drogowe zwrócą błąd API.
Klient nie wywołuje Geoapify bezpośrednio. Limity Firefly wynoszą 30 wyszukiwań/min
oraz 10 podglądów/min na użytkownika; 429 wymaga ograniczenia żądań i odczekania.

Test ręczny na Samsungu: dane podstawowe → Dalej → wybierz dwie miejscowości
z podpowiedzi → wybierz transport → oblicz trasę → sprawdź dystans → zapisz.
Sprawdź też usunięcie/dodanie punktu, zmianę kolejności, powrót między krokami,
niepoprawny tekst bez wybrania sugestii, brak transportu, brak sieci i ponowienie.
Po zapisie sprawdź rzeczywistą podróż na liście oraz linki atrybucji.
Testy automatyczne używają lokalnego adaptera HTTP, bez emulatora i zewnętrznych usług.

APK dla telefonu podłączonego przez USB:

```sh
flutter build apk --debug --target-platform android-arm64 --dart-define=API_BASE_URL=http://localhost:5140/api/
adb -s ID_SAMSUNGA reverse tcp:5140 tcp:5140
adb -s ID_SAMSUNGA install -r build/app/outputs/flutter-apk/app-debug.apk
```

`install -r` aktualizuje istniejącą aplikację bez usuwania danych; nie używaj uninstall
ani czyszczenia danych. Backend musi działać na komputerze na porcie 5140.

## Dashboard / lista podróży (#8)

Start pobiera rzeczywiste podróże użytkownika, pokazuje pusty dziennik albo kolekcję świetlików i kafelki z państwami, nazwą oraz datami. Przewiń w dół od słoika, aby zobaczyć listę. Słoik pokazuje do siedmiu świetlików reprezentujących pierwsze pobrane podróże; pełna lista jest dostępna poniżej. Nie dodajemy przykładowych podróży ani dat. Brak dat ma osobny komunikat, a państwa tranzytowe są pomijane na kafelku.

Kontrakt sprawdzono 2026-12-17 na `atrybel`, commit `6209ab2`: backendowy [PR #16](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/pull/16) pozostaje otwarty. Źródła: [TripsController](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/atrybel/Firefly.Api/Controllers/User/TripsController.cs), [TripListItemDto](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/atrybel/Firefly.Api/Models/Dto/Trips/TripListItemDto.cs), [TripService](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/atrybel/Firefly.Api/Services/TripService.cs). Uruchom backend z tym kontraktem; mobile nie modyfikuje backendu.

- `GET /api/trips?page=1&pageSize=20&sortBy=startdate&sortDirection=desc` zwraca `{items,totalCount,page,pageSize,hasMore}`. „Pokaż więcej podróży” dołącza kolejną stronę, pomijając powtórzone identyfikatory między stronami. Przeciągnięcie listy w dół pobiera pierwszą stronę od nowa. Błąd zachowuje dotychczasowe dane i pozwala ponowić pobieranie; nie jest przedstawiany jako pusty dziennik.
- Przytrzymanie kafelka lub jego menu otwiera edycję/usunięcie. Usuwanie wymaga potwierdzenia z nazwą podróży. `DELETE /api/trips/{guid}` przyjmuje pustą odpowiedź HTTP 200; 404 oznacza, że podróż jest już nieobecna. Błąd usuwania pozostawia kafelek. Po sukcesie odświeżamy pierwszą stronę, aby przesunięcie granic stron nie pomijało elementów. Jeżeli to odświeżenie zawiedzie, usunięty kafelek pozostaje usunięty, a kolejne strony są blokowane do poprawnego odświeżenia. Wynik usuwania jest też widoczny w powiadomieniu.
- Istniejący klient Dio dołącza JWT i obsługuje odświeżanie sesji. Żądania widoku są anulowane przy jego usunięciu. Nie dodano zależności. Dane są parsowane zgodnie z kontraktem, a daty zachowują dzień kalendarzowy zapisany w API, bez przesuwania strefą czasową telefonu.
- Punkty nawigacji: `/trips/new` otwiera formularz #9; `/trips/:tripId/edit` i `/trips/:tripId` pozostają chronionymi sesją ekranami informującymi, że funkcja jest przygotowywana. Identyfikator trafia do docelowego ekranu. Powrót z przyszłego formularza z wynikiem `true` odświeży Dashboard.
- Makiety: [pusty stan](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-1355), [lista i menu](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-1797), [potwierdzenie](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-2651). Lokalne grafiki są w `assets/dashboard/`; PNG świetlików zachowują poświatę z oryginalnych SVG. Wspólne potwierdzenie obsługuje też istniejące wylogowanie, bez zmiany jego działania.

Test ręczny na Samsungu: zaloguj się na konto bez podróży i sprawdź pusty stan oraz „DODAJ ŚWIETLIKA”. Na koncie z podróżami przewiń listę, sprawdź nazwy/daty, otwórz menu przez przytrzymanie i przycisk. Wejdź w przygotowane szczegóły/edycję i wróć. Anuluj usuwanie, następnie usuń świadomie wybraną podróż testową; sprawdź odświeżenie i przejście do pustego stanu po usunięciu ostatniej. Sprawdź brak sieci, ponowienie, przeciąganie w dół i kolejną stronę przy ponad 20 podróżach. Podróże można dodać formularzem opisanym w sekcji #9 lub istniejącym API.

## Profil i ustawienia (#7)

Profil jest dostępny z ikony użytkownika w nagłówku. Pokazuje awatar, nazwę i e-mail oraz pozwala zmienić nazwę, zdjęcie, hasło i widoczność profilu. Korzysta ze wspólnych pól, motywu i nagłówka. Układ karty, edycji i potwierdzenia wylogowania odpowiada makietom studenckim (393 × 852). Liczniki pokazują „—”, ponieważ endpoint profilu nie zwraca statystyk; nie są to zera ani dane przykładowe. Formularz kontaktowy dodano w #18 (opis poniżej).

**Wymagana wersja backendu:** kontrakt zweryfikowano 2026-12-17 na branchu `atrybel` (lokalny HEAD `6209ab2`, zgodny z odczytem endpointów na GitHub). Backendowy `main` nie ma jeszcze widoczności ani zmiany hasła i nie zwraca `isPublic`/`hasPassword`. Do pełnego działania #7 uruchom wersję z tym kontraktem. Mobilka nie odgaduje brakujących ustawień prywatności; niepełna odpowiedź API pokazuje błąd z możliwością ponowienia.

| Operacja | Endpoint i dane |
|---|---|
| Odczyt | `GET profile/me` → `userName`, `email`, `avatarUrl`, `isPublic`, `hasPassword` |
| Nazwa / zdjęcie | `PUT profile/update-profile`, multipart: `Username` i opcjonalnie `Avatar` → `username`, `avatarUrl`, `isPublic` |
| Widoczność | `PATCH profile/visibility`, JSON `{isPublic}` → `{isPublic}` |
| Hasło | `PUT profile/change-password`, JSON `{currentPassword, newPassword}`; dla `hasPassword=false` pomijamy `currentPassword` |
| Wylogowanie | Publiczne `POST authentication/logout`, JSON `{refreshToken}`; nie wymaga ważnego access tokena |

Źródła: [ProfileController](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/atrybel/Firefly.Api/Controllers/User/ProfileController.cs), [ProfileService](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/atrybel/Firefly.Api/Services/ProfileService.cs), [DTO](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/tree/atrybel/Firefly.Api/Models/Dto/Profile), [AuthController](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/atrybel/Firefly.Api/Controllers/AuthController.cs).

- Nazwa korzysta z istniejącej walidacji aplikacji: 3–50 znaków i znaki dopuszczane przy rejestracji. Hasło musi spełniać istniejące reguły Identity; dla kont z hasłem wymagane jest aktualne hasło, a nowe musi być inne. Powtórzenie hasła sprawdzamy lokalnie i nie wysyłamy go do API.
- Jedyną nową bezpośrednią zależnością jest oficjalny [image_picker](https://pub.dev/packages/image_picker), potrzebny do wyboru zdjęcia z systemowej galerii. Brak funkcji aparatu i uprawnień do nagrywania. iOS ma opis dostępu do biblioteki zdjęć. Wybór można anulować. Utracony przy odtworzeniu procesu Androida wynik wyboru jest odzyskiwany po otwarciu profilu, ale nigdy automatycznie wysyłany.
- Zdjęcie: JPG/JPEG, PNG lub WebP, maksymalnie 5 MB; sprawdzane są rozmiar, rozszerzenie i sygnatura. Awatar jest wysyłany dopiero po „ZAPISZ”. Limit odczytu pliku obowiązuje przed wczytaniem bajtów. Publiczny URL zdjęcia (np. Supabase Storage) jest wyświetlany bez JWT. Niepoprawny URL i błąd pobrania pokazują ikonę zastępczą. Multipart jest klonowany przy jednorazowym ponowieniu po refreshu tokena.
- Przełącznik widoczności i dane profilu zmieniają się dopiero po potwierdzeniu przez API. Błędy i niedostępność serwera są widoczne na ekranie. Podczas operacji blokowane są pola, inne operacje i wyjście z formularza.
- „WYLOGUJ SIĘ” otwiera potwierdzenie. Po próbie unieważnienia bieżącego refresh tokena aplikacja czyści lokalną sesję i otwiera logowanie. Przy braku sieci logowanie pokazuje ostrzeżenie o niepotwierdzonym unieważnieniu na serwerze; przy błędzie magazynu osobno ostrzega o pozostałym zapisie sesji. Zakończony refresh nie przywraca wyczyszczonej lokalnej sesji.
- Zmiana hasła w tym API unieważnia refresh tokeny. Po sukcesie mobilka usuwa lokalną sesję, otwiera logowanie i pokazuje potwierdzenie zmiany. Błąd usuwania zapisu sesji nie jest przedstawiany jako błąd samej zmiany hasła.


Test ręczny na Samsungu (USB i backend z powyższym kontraktem):

1. Zaloguj się i otwórz ikonę profilu. Sprawdź nazwę, e-mail, awatar oraz zachowanie po błędzie sieci i ponowieniu.
2. „EDYTUJ PROFIL”: błędna/zajęta nazwa, poprawna zmiana, anulowanie, wybór i odrzucenie zdjęcia. Zapisz JPG/PNG/WebP do 5 MB i ponownie otwórz profil. Sprawdź odrzucenie niedozwolonego lub za dużego pliku.
3. Przełącz profil publiczny/prywatny; ponownie otwórz ekran i sprawdź zapis. Przy braku sieci stan powinien pozostać bez zmian.
4. Zmień hasło: błędne aktualne, słabe nowe, niezgodne powtórzenie, a potem poprawny zapis. Powinno pojawić się logowanie z potwierdzeniem; sprawdź nowe hasło.
5. „WYLOGUJ SIĘ”: anuluj, a potem potwierdź. Po wylogowaniu i użyciu Wstecz nie powinno być dostępu do profilu. Sprawdź również wylogowanie bez sieci i ostrzeżenie na ekranie logowania.

Testy automatyczne korzystają z adaptera API i testowego wyboru zdjęć; nie wymagają emulatora. Prawdziwy wybór zdjęcia, zapis do storage i komunikację z uruchomionym API należy sprawdzić na telefonie.

Makiety zweryfikowane 2026-12-17: [profil](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-3853), [edycja](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-4137), [wylogowanie](https://www.figma.com/design/uSW0uGgnInfrPKOSS4LIaL/PUM-PZ?node-id=2-3913). Edycja ma wspólne „ZAPISZ” i „ANULUJ”; puste pola hasła pozostawiają hasło bez zmian. Najpierw zapisujemy profil, następnie ewentualnie zmieniamy hasło. Błąd drugiej operacji pozostawia formularz i informację o zapisaniu profilu. Pole aktualnego hasła jest wymagane kontraktem API dla kont z hasłem, choć nie występuje w makiecie. E-mail zachowano zgodnie z wymaganiami #7. Wykorzystano istniejącą dekorację SVG nagłówka, pola i motyw; bez nowych zależności.

## Odzyskiwanie i reset hasła (#5)

- Logowanie → „Nie pamiętam hasła” otwiera formularz e-mail. Publiczne `POST authentication/forgot-password` wysyła tylko `{email}` i przyjmuje pustą odpowiedź HTTP 200. Potwierdzenie „Jeśli konto z tym adresem istnieje…” nie ujawnia istnienia konta. Zmiana adresu pozwala wysłać kolejne żądanie.
- Backend generuje adres `{FRONTEND_BASE_URL}/reset-password?token=…&email=…`, kodując query przez `WebUtility.UrlEncode`. Opcjonalne `frontendOrigin` może wskazywać tylko skonfigurowany origin HTTP/HTTPS; aplikacja pomija je i korzysta z domyślnego frontendu backendu. Nie wysyła wymyślonego schematu mobilnego. Wysyłka wymaga poprawnych ustawień frontendu oraz poczty na backendzie.
- „Mam już link lub token” otwiera reset. Można wkleić cały link z maila (adres i token są uzupełniane automatycznie) albo sam token i adres e-mail. Link jest parsowany lokalnie, bez otwierania jego adresu ani pobierania danych z jego hosta. Query jest dekodowane raz; znaki `+`, `/` i `=` tokena są zachowywane. To token ASP.NET Identity, a nie JWT ani krótki kod numeryczny.
- Publiczne `POST authentication/reset-password` wysyła `{email, token, newPassword}`. Powtórzenie hasła jest sprawdzane lokalnie, opcjonalne `username` pozostaje poza zakresem. Obowiązuje istniejąca walidacja e-mail i reguły Identity: minimum 8 znaków, mała i wielka litera, cyfra oraz znak specjalny. Nie przycinamy hasła i nie kodujemy ponownie tokena w JSON.
- Formularze blokują pola, nawigację i ponowne wysyłanie podczas żądania. Pokazują błędy API, tokena, sieci, limitu prób i serwera. Po udanej zmianie hasła czyszczone są pola z sekretami i stara lokalna sesja, ponieważ backend unieważnia refresh tokeny. Błąd usuwania zapisu sesji jest pokazywany osobno od potwierdzenia zmiany hasła. Aplikacja nie loguje automatycznie.
- Router obsługuje `/reset-password?email=…&token=…` i zachowuje dane przy przejściu przez Splash. Ekran jest dostępny również przy istniejącej sesji. Token nie trafia do trwałego magazynu ani logów. Nie skonfigurowano systemowych Android App Links/iOS Universal Links: obecny mail otwiera frontend webowy; w mobilce należy użyć wklejenia linku. Automatyczne otwieranie aplikacji wymaga ustalenia domeny i jej konfiguracji po stronie hostingu.

Kontrakt sprawdzono 2026-12-17: [AuthController](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/main/Firefly.Api/Controllers/AuthController.cs), [DTO obu operacji](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/main/Firefly.Api/Models/Dto/Auth/ForgotPasswordDto.cs), [AuthService](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/main/Firefly.Api/Services/Auth/AuthService.cs), [FrontendOriginResolver](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web/blob/main/Firefly.Api/Services/Auth/FrontendOriginResolver.cs). Użyto istniejących pól i nagłówka logowania. Układ oparto na wcześniejszym odczycie makiet `39:1747`, `41:1817`, `133:2376`, `133:2450`; aktualny odczyt i pełne porównanie wizualne blokują limit Figma MCP i wymagane logowanie w przeglądarce.

Test ręczny: Logowanie → „Nie pamiętam hasła” → błędny, a następnie poprawny e-mail → „WYŚLIJ LINK”. Sprawdź potwierdzenie i mail, wybierz „Mam już link lub token” i wklej pełny link. Sprawdź słabe/niezgodne hasła, a potem poprawną zmianę i logowanie nowym hasłem. Ponowne użycie tego samego linku powinno pokazać błąd API. Sprawdź również brak sieci oraz przewijanie z otwartą klawiaturą i dużym tekstem. Prawdziwe wysłanie maila wymaga backendu i poprawnej konfiguracji poczty.

Testy bez emulatora:

```sh
dart format --output=none --set-exit-if-changed lib test integration_test test_driver
flutter analyze --no-pub
flutter test --no-pub
```

Aktualizacja telefonu przez USB z zachowaniem danych (zastąp `ID_SAMSUNGA` identyfikatorem z `adb devices`):

```sh
flutter build apk --debug --target-platform android-arm64 --dart-define=API_BASE_URL=http://localhost:5140/api/
adb -s ID_SAMSUNGA reverse tcp:5140 tcp:5140
adb -s ID_SAMSUNGA install -r build/app/outputs/flutter-apk/app-debug.apk
```

Ten wariant debug łączy telefon z lokalnym backendem przez USB. Po odłączeniu telefonu trzeba użyć dostępnego adresu HTTPS API albo ponownie podłączyć USB i ustawić `adb reverse`. Instalacja nie uruchamia backendu.

## Splash, onboarding i przywracanie sesji (#3)

- Splash pozostaje widoczny do zakończenia odczytu sesji. JWT z poprawnym `exp` i ewentualnym `nbf` jest przywracany lokalnie, z 30-sekundowym marginesem przed wygaśnięciem. Odczyt payloadu sprawdza czas ważności, nie podpis; autoryzację potwierdza backend przy żądaniach chronionych.
- Wygasły lub niepoprawny JWT uruchamia publiczne `POST authentication/refresh-token` z `{refreshToken}`. API zwraca `{token, refreshToken}`; cała zrotowana para trafia do istniejącego Secure Token Storage przed otwarciem Dashboardu. Refresh token jest nieprzezroczysty; jego termin ważności i unieważnienie sprawdza wyłącznie API.
- HTTP 400/401/403 z odświeżania oraz niepoprawna odpowiedź sesji kończą lokalną sesję. Brak sieci, HTTP 429 i błędy serwera zachowują zapis do ponownej próby. Splash pozwala ponowić odczyt lub przejść do Onboardingu bez aktywowania sesji.
- HTTP 401 chronionego żądania uruchamia jedno wspólne odświeżanie dla równoczesnych żądań. Żądanie jest ponawiane najwyżej raz; kolejny 401 kończy sesję. Stara odpowiedź nie może unieważnić nowej sesji, a zakończony refresh nie przywróci sesji po wylogowaniu.
- Onboarding ma przewijanie poziome, przyciski dalej/pomiń/rozpocznij i wskaźniki slajdów. Na niskim ekranie lub przy dużym tekście treść przewija się także pionowo. Nie zapisuje znacznika „obejrzano”; każde uruchomienie bez aktywnej sesji prowadzi do Onboardingu zgodnie z Issue.
- Ilustracje i dekoracje pochodzą z makiet Figma `7:139`, `7:294`, `20:394`, `20:536`. PNG zachowują filtry poświaty nieobsługiwane przez renderer SVG; oryginalne SVG są zachowane jako źródła. Nie dodano zależności.

Test ręczny: uruchom aplikację bez sesji, przewiń wszystkie slajdy w obie strony i sprawdź wejście do obu formularzy. Zaloguj się i zrestartuj aplikację przed oraz po wygaśnięciu JWT (15 minut według aktualnego API). Sprawdź też wygasły/unieważniony refresh, brak sieci podczas odświeżania, ponowienie i wylogowanie. Nie powinno być przejściowego ekranu logowania przed Dashboardem.

Test Androida z testowym adapterem API i rzeczywistym Secure Token Storage:

```sh
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/onboarding_test.dart -d emulator-5554
```

Zapisuje `.review/splash.png` i `.review/onboarding-1.png`–`onboarding-3.png`, sprawdza oba formularze oraz przywrócenie wygasłej sesji z rotacją tokenów. Używa fikcyjnych danych i czyści sesję przed/po teście; uruchamiaj na urządzeniu testowym.

W terminalu z uruchomionym `flutter run`: `r` odświeża kod, `R` restartuje aplikację, a `q` kończy uruchomienie.

## Obejrzenie dolnego paska i pozostałych ekranów

Na uruchomionym emulatorze wykonaj:

```sh
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_navigation_test.dart -d emulator-5554
```

To automatyczny test, a nie tryb ręcznego przeglądania. Wypełnia rejestrację i logowanie, korzysta z testowego adaptera API, sprawdza zapis sesji, przechodzi przez Start, Mapę, Społeczność, Statystyki i Profil oraz sprawdza powrót i lokalne wylogowanie. Nie wymaga backendu. Zrzuty zapisuje w `.review/auth-login.png`, `.review/auth-register.png` i `.review/home.png`.

Test używa fikcyjnych tokenów i czyści lokalną sesję przed i po uruchomieniu. Uruchamiaj go na urządzeniu przeznaczonym do testów. Do zwykłej aplikacji wrócisz przez `flutter run -d emulator-5554`.

## Konfiguracja API

```sh
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5140/api/
```

Adres musi kończyć się `/api/`. Powyższy adres jest domyślny w debug. `10.0.2.2` oznacza komputer gospodarza widziany z emulatora Androida; `localhost` oznacza sam emulator. Port 5140 pochodzi z profilu HTTP backendu. Przy Dockerze sprawdź mapowanie portów.

Dla telefonu podłączonego przez USB:

```sh
adb reverse tcp:5140 tcp:5140
flutter run -d ID_TELEFONU --dart-define=API_BASE_URL=http://localhost:5140/api/
```

HTTP jest dozwolone tylko w debug na Androidzie dla `10.0.2.2`, `localhost` i `127.0.0.1`. Pozostałe adresy, iOS oraz wersje profile/release wymagają HTTPS z poprawnym certyfikatem. W profile/release trzeba jawnie podać adres API.

## Testy i APK

```sh
dart format --output=none --set-exit-if-changed lib test integration_test test_driver
flutter analyze
flutter test
flutter build apk --debug
```

APK: `build/app/outputs/flutter-apk/app-debug.apk`. Podpisanie wydania produkcyjnego nie jest skonfigurowane.

## Katalogi

- `lib/app/` — zależności, router i motyw.
- `lib/core/` — konfiguracja API, klient HTTP, sesja i magazyn tokenów.
- `lib/shared/widgets/` — nagłówek, dolny pasek i ikony.
- `lib/features/` — ekrany pogrupowane według funkcji.
- `assets/` — lokalne ikony, fonty i ich licencje.

Klient API jest dostępny przez `AppDependencies.api.dio`. Endpointy podawaj względem `/api/`, bez początkowego ukośnika, np. `profile/me`. Dla żądań publicznych ustawiaj `Options(extra: {JwtInterceptor.requiresAuth: false})`; pozostałe otrzymują aktualny JWT.

`session.signIn()` zapisuje parę tokenów i otwiera część główną. `session.restore()` przywraca sesję przy starcie, a klient API obsługuje refresh po 401. `session.signOut()` czyści lokalną sesję. Do wylogowania użytkownika używaj `auth.logout()`, które próbuje unieważnić refresh token na API, czyści lokalne tokeny i kieruje do logowania. Tokenów i haseł nie zapisujemy w kodzie ani logach.

## Społeczność — Issue #17

Wymagany backend: `feat/10-social-profiles`. Wszystkie odczyty społeczności
wymagają JWT, także publiczne profile. Kontrakt sprawdzono na `f50ccbd`:

- `GET community/users?query=...&page=1&pageSize=20`: publiczne nazwy, 2–100 znaków po trim, debounce 400 ms, przycisk „Więcej profili”.
- `GET community/users/{userId}`: wyłącznie nazwa, awatar i publiczny identyfikator; bez e-maila i danych konta.
- `GET community/users/{userId}/trips?page=1&pageSize=10`: stronicowane karty podróży.
- `GET community/users/{userId}/trips/{tripId}`: istniejący `TripDetails`, w tym zapisany GeoJSON. Nie ma ponownego trasowania ani wywołań Geoapify.

Publiczny profil pokazuje mapę **wczytanych** podróży; kolejne strony dodają
trasy i punkty z identyfikatorami obejmującymi ID podróży. Szczegóły są pobierane
najwyżej po dwa równocześnie. Mapa zachowuje legendę transportu i atrybucje
MapLibre/OpenFreeMap/OSM oraz danych tras. Częściowy błąd pobierania geometrii
jest sygnalizowany przy mapie. Liczniki na kartach użytkowników mają „—”,
ponieważ publiczny kontrakt nie udostępnia statystyk; aplikacja ich nie zgaduje.

Karty i ekran szczegółów są współdzielone z własnymi podróżami, ale publiczna
nawigacja nie udostępnia menu, edycji ani usuwania. Nie używa endpointów
własnych podróży. 403 usuwa profil, listę i geometrię również z widoku pod
otwartymi szczegółami, **bez wylogowania**. 404 także usuwa podgląd.
Odświeżenie, powrót ze szczegółów i wznowienie aktywnego profilu ponownie
weryfikują widoczność. Zmiana konta usuwa dane, a anulowane/spóźnione odpowiedzi
nie mogą przywrócić starego podglądu. Brak trwałego cache publicznych danych.

429 pokazuje komunikat i blokuje kolejne wywołania społeczności przez czas
`Retry-After` (domyślnie 60 s); ponowienie jest ręczne. Backend ma limity
30 wyszukiwań/min/użytkownika, 60 odczytów/min/użytkownika oraz globalne
60 żądań/min/IP. Nie są potrzebne nowe klucze ani zależności.

Przykład debugowania na Samsungu przez USB:

```powershell
adb reverse tcp:5140 tcp:5140
flutter build apk --debug --target-platform android-arm64 --dart-define=API_BASE_URL=http://127.0.0.1:5140/api/
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

Backend uruchom osobno na wskazanym branchu i własnej lokalnej bazie, zgodnie
z jego README. Sam wybór brancha nie aktualizuje uruchomionego kontenera API.
Testy `test/community/community_test.dart` używają atrap HTTP, bez emulatora.
Ręcznie na dwóch kontach sprawdź wyszukiwanie i paginację, profil/trasę bez
edycji, zmianę publiczny → prywatny (odświeżenie usuwa dane, sesja pozostaje),
brak wyników, tryb offline, 429 i powrót do profilu.

## Formularz kontaktowy — Issue #18

„Masz pytanie? SKONTAKTUJ SIĘ Z NAMI” w profilu i jego ustawieniach otwiera
formularz zgodny z makietą kontaktu. Anulowanie zachowuje niezapisane zmiany
profilu. E-mail jest pobierany ponownie przez `GET profile/me` i wyświetlany
tylko do odczytu. Błąd pobrania adresu blokuje wysyłkę; ponowienie zachowuje
wpisaną wiadomość.

Kontrakt zweryfikowano na backendowym `feat/10-social-profiles` (`f50ccbd`):

```http
POST /api/profile/contact
Authorization: Bearer <access-token>
Content-Type: application/json

{"message":"Treść wiadomości do autorów aplikacji."}
```

Mobilka wymaga **10–3000 znaków po trim** (długość UTF-16 zgodna z limitem .NET).
Backend wymaga niepustej treści do 3000 znaków i opcjonalnie przyjmuje `subject`
do 150 znaków; formularz pomija temat. Adres i nazwa nadawcy są ustalane przez
backend z konta użytkownika, nie są przesyłane w body.

Potwierdzenie pojawia się wyłącznie po HTTP 200, także z pustym body. Formularz
czyści wtedy treść i nie pozwala wysłać jej ponownie. Podczas żądania blokuje
edycję, zamknięcie, Wstecz i wielokrotne wysłanie. Błędy zachowują treść;
nie ma automatycznych powtórek POST. Po timeout lub błędzie poczty wynik
dostarczenia może być nieznany — przed ręcznym ponowieniem sprawdź pocztę.
Zmiana konta usuwa adres i szkic oraz odrzuca spóźnione odpowiedzi. Formularz
nie zapisuje szkiców trwale ani nie loguje treści. 403/429 nie wylogowuje;
401 korzysta z istniejącej obsługi sesji.

Limit backendu: **3 żądania na 15 minut/użytkownika**, dodatkowo globalny
limiter API. 400/403/429/5xx oraz błędy sieci są prezentowane w formularzu.
Wysyłka wymaga skonfigurowanej poczty i adresu administratora na backendzie,
zgodnie z jego README. Mobilka nie wymaga nowych sekretów ani bibliotek.

Testy `test/profile/contact_dialog_test.dart` używają wyłącznie atrap HTTP.
Ręcznie sprawdź na lokalnej/testowej konfiguracji poczty: poprawny e-mail,
walidację 9/10/3000/3001 znaków, klawiaturę, anulowanie, pojedynczą wysyłkę,
potwierdzenie oraz błędy i limit. Instalacja Samsunga pozostaje zgodna
z poleceniami debug/`adb install -r` opisanymi wyżej.
