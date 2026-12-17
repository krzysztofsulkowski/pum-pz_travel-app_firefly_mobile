# Firefly

Dziennik podróży na Androida i iOS.

[Makiety w Figmie](https://www.figma.com/design/YDkTKQvFAz0C03pz7VSTop?node-id=0-1) · [Backend](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web)

## Wymagania

- Flutter **3.50.1 stable** z Dartem **3.14.0**, dostępny w PATH.
- Git.
- Android Studio z dołączonym JDK i pakietami Android SDK: Platform 36, Build-Tools 36, Platform-Tools, Android Emulator oraz NDK **28.2.13676358**.
- Emulator, np. Pixel 8, albo telefon z włączonym debugowaniem USB.
- Do iOS: macOS, Xcode i symulator iPhone'a.

Pluginy Androida korzystają również z Platform 35 i CMake 3.22.1. Gradle pobiera je podczas pierwszego budowania. Potrzebny jest Internet i kilka GB wolnego miejsca. Obsługiwane systemy to Android od API 24 i iOS od wersji 15.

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

`session.signIn()` zapisuje parę tokenów i otwiera część główną. `session.restore()` przywraca sesję przy starcie, a klient API obsługuje refresh po 401. `session.signOut()` czyści lokalną sesję; unieważnienie sesji na backendzie wymaga osobnego podłączenia. Tokenów i haseł nie zapisujemy w kodzie ani logach.
