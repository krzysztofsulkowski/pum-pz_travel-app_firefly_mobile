# Firefly — aplikacja mobilna

Dziennik podróży na Androida i iOS, przygotowywany na PUM i Projekt zespołowy.

Na tym etapie repozytorium zawiera szkielet aplikacji: nawigację, wspólny motyw, klienta API i bezpieczny magazyn tokenów. Ekrany są zastępcze. Formularze logowania, dane podróży, mapy i statystyki będą dodawane w kolejnych zadaniach.

[Zadanie #2](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_mobile/issues/2) · [Makiety w Figmie](https://www.figma.com/design/YDkTKQvFAz0C03pz7VSTop?node-id=0-1) · [Backend](https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_backend-web)

## Co trzeba zainstalować

- Flutter **3.50.1 stable**, razem z dołączonym Dartem **3.14.0**. Dodaj katalog `flutter/bin` do PATH. Na czas tego zadania używamy tej samej wersji lokalnie i w CI.
- Git.
- Android Studio z Android SDK Platform 36, Build-Tools 36, Platform-Tools, NDK (Side by side) **28.2.13676358** i Android Emulatorem. JDK może pochodzić z Android Studio. Skonfiguruj urządzenie wirtualne, np. Pixel 8.
- Edytor z obsługą Fluttera, np. VS Code z rozszerzeniami Flutter i Dart.
- Do uruchomienia na iOS: macOS, Xcode z narzędziami wiersza poleceń i symulator iPhone'a. Na Windowsie można pracować nad wspólnym kodem, ale nie zbuduje się wersji iOS.

Projekt ma identyfikator `pl.firefly.mobile`. Minimalny Android to API 24, zgodnie z używanym Flutter SDK; konfiguracja iOS startuje od iOS 15.

Po instalacji sprawdź środowisko:

```sh
flutter --version
flutter doctor -v
```

Jeśli doctor zgłasza brak zaakceptowanych licencji Androida, uruchom `flutter doctor --android-licenses` i przeczytaj warunki. Brak narzędzi Visual Studio do C++ nie przeszkadza w pracy nad Androidem i iOS.

NDK wybierzesz w Android Studio: SDK Manager → SDK Tools → Show Package Details → NDK (Side by side). Jeśli nowy Android CLI nie radzi sobie z automatyczną instalacją uruchomioną przez Gradle, można użyć pełnych nazw pakietów:

```sh
android --no-metrics sdk install ndk/28.2.13676358
android --no-metrics sdk install platforms/android-36
```

Te polecenia pobierają pakiety do Android SDK, poza repozytorium. Pluginy korzystają też z Platform 35 i CMake 3.22.1; Gradle pobiera je podczas pierwszego budowania. Potrzebny jest Internet i kilka GB wolnego miejsca. Gradle ma limit 3 GB pamięci i dwóch workerów; przy małej ilości RAM uruchamiaj testy, budowanie i emulator kolejno.

## Pierwsze uruchomienie

```sh
git clone https://github.com/krzysztofsulkowski/pum-pz_travel-app_firefly_mobile.git
cd pum-pz_travel-app_firefly_mobile
flutter pub get
flutter emulators
```

Uruchom wybrany emulator w Android Studio lub z terminala:

```sh
flutter emulators --launch Pixel_8
flutter devices
flutter run -d emulator-5554
```

Nazwę emulatora i identyfikator urządzenia weź z wyników poleceń — u Ciebie mogą być inne. Po starcie zobaczysz szkielet ekranu logowania. Możesz przejść do rejestracji i przypomnienia hasła. Na razie nie ma formularza ani możliwości zalogowania się z tego ekranu.

Sama aplikacja i testy jednostkowe nie wymagają uruchomionego backendu. Na tym etapie żaden ekran nie wysyła żądań do API.

## Adres API

Adres podajemy przez `--dart-define`, z końcówką **`/api/`**:

```sh
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5140/api/
```

To także domyślny adres w trybie debug. `10.0.2.2` oznacza komputer gospodarza widziany z emulatora Androida. `localhost` w emulatorze oznacza sam emulator. Port 5140 pochodzi z profilu HTTP backendu; jeśli backend działa przez Docker, sprawdź mapowanie portów.

Dla telefonu podłączonego przez USB można przekierować port przez adb:

```sh
adb reverse tcp:5140 tcp:5140
flutter run -d ID_TELEFONU --dart-define=API_BASE_URL=http://localhost:5140/api/
```

Lokalne HTTP działa wyłącznie w debug na Androidzie dla `10.0.2.2`, `localhost` i `127.0.0.1`. Pozostałe adresy muszą używać HTTPS z poprawnym certyfikatem. Nie wyłączamy walidacji TLS. Dotyczy to również testowania API z symulatora iOS.

W trybie profile/release adres HTTPS jest wymagany, bez domyślnego serwera. Nie dodawaj haseł ani tokenów do `--dart-define`, plików konfiguracji czy repozytorium. Adres API nie jest sekretem.

## Nawigacja i wygląd

Dolny pasek odpowiada makietom: **Start, Mapa, Społeczność, Statystyki**. Profil otwieramy ikoną w nagłówku. Ekrany uwierzytelniania są poza głównym układem aplikacji. Każda zakładka ma osobny stos nawigacji; profil wraca do poprzedniego widoku.

Motyw znajduje się w `lib/app/theme/`. Używamy kolorów i fontów z Figmy: Fredoka One, Figtree i Caveat. Fonty i ikony są lokalnymi assetami, więc ich wyświetlanie nie wymaga Internetu. Licencje fontów znajdują się w `assets/fonts/`. Fredoka One pochodzi z archiwalnego wydania Google Fonts `be2838a23fd2918408e22b25c54135da76525ff6`, pozostałe fonty z repozytorium Google Fonts. Własne widgety korzystają z `material_ui`, pakietu używanego przez generator Fluttera 3.50.1.

## Gdzie dodawać kod

```text
lib/
  app/                 uruchomienie aplikacji, zależności, router i motyw
  core/
    config/            adres i zasady dostępu do API
    network/           Dio i interceptor JWT
    session/           stan sesji i model pary tokenów
    storage/           interfejs magazynu i secure storage
  shared/widgets/      nagłówek, pasek nawigacji, ikony
  features/            osobne katalogi ekranów i kolejnych funkcji
```

Nowy ekran dodawaj w odpowiednim `features/`, a trasę w `app/router/`. Korzystaj ze wspólnego motywu zamiast przepisywać kolory i fonty. Istniejące ekrany zastępcze są miejscem do podłączenia kolejnych Issues.

Zależności aplikacji powstają w `AppDependencies.production()`. W testach można przekazać własny kontroler sesji i magazyn. Nowy kod API powinien otrzymać wspólnego klienta przez konstruktor.

### Podłączenie logowania w kolejnym zadaniu

Backend przyjmuje `POST /api/authentication/login` z polami `identifier` i `password`. Zwraca `token` i `refreshToken`.

Przykład użycia istniejącego klienta po dodaniu formularza:

```dart
final response = await dependencies.api.dio.post<Map<String, dynamic>>(
  'authentication/login',
  data: {'identifier': identifier, 'password': password},
  options: Options(extra: {JwtInterceptor.requiresAuth: false}),
);
await dependencies.session.signIn(SessionTokens.fromJson(response.data!));
```

Ten fragment wymaga importów Dio, `JwtInterceptor` i `SessionTokens` oraz obsługi błędów i sprawdzenia odpowiedzi w docelowym formularzu. Zapis sesji następuje przed przejściem do części głównej. Nie zapisujemy hasła.

Pozostałe żądania automatycznie otrzymują aktualny access token. Ścieżki podawaj względem `/api/`, np. `profile/me`. Dla endpointów publicznych ustawiaj `requiresAuth: false`. Klient blokuje obce adresy oraz automatyczne przekierowania.

`SecureTokenStore` zapisuje parę tokenów w jednym zaszyfrowanym rekordzie, a na iOS korzysta z Keychain bez synchronizacji między urządzeniami. `read()` udostępnia zapisane tokeny dla przyszłej obsługi startu aplikacji; sam ich odczyt nie potwierdza ważności sesji.

Automatyczne przywracanie sesji, odświeżanie tokenów oraz wylogowanie po stronie backendu nie są częścią tego szkieletu. JWT backendu wygasa po 15 minutach. Obecnie `401` chronionego żądania czyści lokalną sesję i wraca do logowania. `403`, błąd sieci i błąd serwera nie wylogowują użytkownika. Przy przyszłym refresh trzeba uwzględnić rotację tokenów i równoległe żądania. `session.signOut()` czyści wyłącznie sesję lokalną; unieważnienie refresh tokena na serwerze należy podłączyć osobno.

Błędy Dio oraz `SessionStorageException` należy obsłużyć w funkcji, która wywołuje operację. Nie loguj nagłówków autoryzacji, obiektów żądań ani treści odpowiedzi zawierających tokeny. Klient nie ponawia sam operacji zapisujących dane.

## Testy i sprawdzenie zmian

```sh
dart format --output=none --set-exit-if-changed lib test integration_test test_driver
flutter analyze
flutter test
flutter build apk --debug
```

APK znajdziesz w `build/app/outputs/flutter-apk/app-debug.apk`. To wersja deweloperska; podpisanie wydania produkcyjnego nie jest jeszcze skonfigurowane.

Test na uruchomionym Pixelu 8:

```sh
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/app_navigation_test.dart -d emulator-5554
```

Test sprawdza ekran logowania, cztery zakładki, wejście do profilu i powrót oraz rzeczywisty zapis i usunięcie tokenów w magazynie Androida. Stan zalogowany jest wstrzykiwany tylko przez test, z fikcyjnymi tokenami; nie kontaktuje się z API. Test czyści rekord sesji przed i po uruchomieniu, więc używaj emulatora przeznaczonego do testów. Podglądy zapisują się w lokalnym `.review/`, wykluczonym z Gita.

Do testu ręcznego po zwykłym `flutter run`: sprawdź uruchomienie logowania, przejście do rejestracji, powrót i przypomnienie hasła. Część główną do czasu realizacji logowania sprawdzamy powyższym testem integracyjnym, bez dodawania obejścia do aplikacji.

CI uruchamia formatowanie, analizę i testy po pushu oraz przy Pull Requestach. Test emulatora i build iOS wymagają osobnego sprawdzenia; ten workflow ich nie wykonuje.

## Praca w zespole

Zadania robimy na osobnych gałęziach, np. `ksulkowski/feat/2-flutter-init-navigation`. PR powinien mieć numer Issue w tytule i opis zmian oraz testów. Do `main` włączamy zmiany dopiero po przejściu CI i dwóch approvals, przez squash merge. Nie dodajemy do repo plików SDK, lokalnych ścieżek, sekretów ani kluczy podpisujących.
