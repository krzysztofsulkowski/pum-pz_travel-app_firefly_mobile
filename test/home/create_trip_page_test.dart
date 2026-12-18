import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/router/app_routes.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/home/data/trip_draft.dart';
import 'package:firefly_mobile/features/home/presentation/create_trip_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/trip_stages_test_data.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  setUp(() {
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (request) async => routeResponse(request),
    );
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  TripDraft readyDraft() => TripDraft(
    title: 'Weekend',
    startDate: DateTime(2026, 3, 10),
    endDate: DateTime(2026, 3, 10),
    stops: readyStops(),
  );

  Future<void> start(
    WidgetTester tester, {
    TripDraft? draft,
    bool fullApp = false,
  }) async {
    await deps.session.signIn(testTokens());
    if (fullApp) {
      await tester.pumpWidget(FireflyApp(dependencies: deps));
    } else {
      final router = GoRouter(
        initialLocation: AppRoutes.newTrip,
        routes: [
          GoRoute(
            path: AppRoutes.newTrip,
            builder: (_, state) =>
                CreateTripPage(repository: deps.trips, initialDraft: draft),
          ),
          GoRoute(
            path: AppRoutes.home,
            builder: (_, state) => const Scaffold(body: Text('Lista podróży')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await reveal(tester, target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, String name, String text) async {
    await reveal(tester, key(name));
    await tester.enterText(key(name), text);
    await tester.pumpAndSettle();
  }

  Future<void> dateInput(WidgetTester tester) async {
    await tap(tester, key('create-trip-calendar'));
    expect(find.text('Daty podróży'), findsOneWidget);
    await tap(tester, key('trip-date-input-mode'));
  }

  Finder dateFields() => find.descendant(
    of: find.byType(DateRangePickerDialog),
    matching: find.byType(TextField),
  );
  Future<void> chooseDay(WidgetTester tester) async {
    await dateInput(tester);
    expect(dateFields(), findsNWidgets(2));
    await tester.enterText(dateFields().at(0), '10.03.2026');
    await tester.enterText(dateFields().at(1), '10.03.2026');
    await tap(tester, find.text('ZATWIERDŹ').last);
    expect(find.byType(DateRangePickerDialog), findsNothing);
  }

  testWidgets('empty and overlong fields block submission locally', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, key('create-trip-save'));
    expect(find.text('Podaj nazwę podróży.'), findsOneWidget);
    expect(key('create-trip-date-error'), findsOneWidget);
    expect(backend.requests, isEmpty);
    await enter(tester, 'create-trip-title', 'x' * 151);
    await enter(tester, 'create-trip-description', 'x' * 2001);
    await tap(tester, key('create-trip-save'));
    expect(
      find.text('Nazwa może mieć maksymalnie 150 znaków.'),
      findsOneWidget,
    );
    expect(
      find.text('Opis może mieć maksymalnie 2000 znaków.'),
      findsOneWidget,
    );
    expect(backend.requests, isEmpty);
  });
  testWidgets(
    'Polish date input rejects reversed range and accepts a single day',
    (tester) async {
      await start(tester);
      await dateInput(tester);
      await tester.enterText(dateFields().at(0), '10.03.2026');
      await tester.enterText(dateFields().at(1), '09.03.2026');
      await tap(tester, find.text('ZATWIERDŹ').last);
      expect(find.byType(DateRangePickerDialog), findsOneWidget);
      await tester.enterText(dateFields().at(1), '10.03.2026');
      await tap(tester, find.text('ZATWIERDŹ').last);
      expect(find.text('10.03.2026'), findsNWidgets(2));
      expect(backend.requests, isEmpty);
    },
  );
  testWidgets('cancelling calendar retains the draft dates', (tester) async {
    await start(tester, draft: readyDraft());
    await dateInput(tester);
    await tester.enterText(dateFields().at(0), '11.03.2026');
    await tester.enterText(dateFields().at(1), '12.03.2026');
    await tap(tester, find.text('ANULUJ').last);
    expect(find.text('10.03.2026'), findsNWidgets(2));
    expect(backend.requests, isEmpty);
  });
  Future<void> calculate(WidgetTester tester) async {
    await tap(tester, key('create-trip-save'));
    await tap(tester, key('stage-preview'));
    expect(key('stage-total'), findsOneWidget);
  }

  testWidgets('API error retains all steps and supports explicit save retry', (
    tester,
  ) async {
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (request) async => request.path == 'trips'
          ? AuthTestBackend.json('{"detail":"Nie zapisano podróży."}', 400)
          : routeResponse(request),
    );
    await start(tester, draft: readyDraft());
    await enter(tester, 'create-trip-description', 'Moje notatki');
    await calculate(tester);
    await tap(tester, key('create-trip-save'));
    expect(find.text('Nie zapisano podróży.'), findsOneWidget);
    await tap(tester, key('create-trip-back'));
    expect(
      tester.widget<TextFormField>(key('create-trip-title')).controller!.text,
      'Weekend',
    );
    expect(
      tester
          .widget<TextFormField>(key('create-trip-description'))
          .controller!
          .text,
      'Moje notatki',
    );
    expect(find.text('10.03.2026'), findsNWidgets(2));
    await tap(tester, key('create-trip-save'));
    expect(
      tester.widget<TextField>(key('stage-place-0')).controller!.text,
      'Berlin',
    );
    expect(key('stage-total'), findsOneWidget);
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (request) async => routeResponse(request),
    );
    await tap(tester, key('create-trip-save'));
    expect(find.text('Lista podróży'), findsOneWidget);
  });

  testWidgets(
    'pending save locks stages, cancel, repeated save and system back',
    (tester) async {
      final response = Completer<ResponseBody>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (request) => request.path == 'trips'
            ? response.future
            : Future.value(routeResponse(request)),
      );
      await start(tester, draft: readyDraft());
      await calculate(tester);
      await tester.tap(key('create-trip-save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<TextField>(key('stage-place-0')).enabled, isFalse);
      expect(
        tester.widget<TextButton>(key('create-trip-cancel')).onPressed,
        isNull,
      );
      await tester.tap(key('create-trip-save'));
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(key('create-trip-page'), findsOneWidget);
      expect(backend.requests.where((r) => r.path == 'trips'), hasLength(1));
      response.complete(AuthTestBackend.json('{}', 201));
      await tester.pumpAndSettle();
      expect(find.text('Lista podróży'), findsOneWidget);
    },
  );

  testWidgets('minimum points and selected transport gate preview and save', (
    tester,
  ) async {
    await start(
      tester,
      draft: TripDraft(
        title: 'Journey',
        startDate: DateTime(2026, 3, 10),
        endDate: DateTime(2026, 3, 10),
      ),
    );
    await tap(tester, key('create-trip-save'));
    await tap(tester, key('stage-preview'));
    expect(
      find.text('Wybierz każdą miejscowość z listy podpowiedzi.'),
      findsOneWidget,
    );
    await tap(tester, key('stage-remove-1'));
    await tap(tester, key('stage-preview'));
    expect(find.text('Dodaj co najmniej dwa punkty podróży.'), findsOneWidget);
    await tap(tester, key('create-trip-save'));
    expect(
      backend.requests.where(
        (r) => r.path == 'trips' || r.path == 'trips/route-preview',
      ),
      isEmpty,
    );
  });

  testWidgets(
    'autocomplete debounces, selected coordinates clear after editing and query survives back',
    (tester) async {
      await start(tester, draft: readyDraft());
      await tap(tester, key('create-trip-save'));
      await reveal(tester, key('stage-place-0'));
      await tester.enterText(key('stage-place-0'), 'Be');
      await tester.pump(const Duration(milliseconds: 500));
      expect(backend.requests.where((r) => r.path == 'places/search'), isEmpty);
      await tester.enterText(key('stage-place-0'), 'Ber');
      await tester.pump(const Duration(milliseconds: 200));
      await tester.enterText(key('stage-place-0'), 'Berlin');
      await tester.pump(const Duration(milliseconds: 449));
      expect(backend.requests.where((r) => r.path == 'places/search'), isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(
        backend.requests.where((r) => r.path == 'places/search'),
        hasLength(1),
      );
      await tap(tester, find.widgetWithText(TextButton, berlin.formatted));
      await tap(tester, key('stage-preview'));
      expect(key('stage-total'), findsOneWidget);
      await reveal(tester, key('stage-place-0'));
      await tester.enterText(key('stage-place-0'), 'Other');
      await tester.pump();
      expect(key('stage-total'), findsNothing);
      await tap(tester, key('create-trip-back'));
      await tap(tester, key('create-trip-save'));
      expect(
        tester.widget<TextField>(key('stage-place-0')).controller!.text,
        'Other',
      );
    },
  );

  testWidgets(
    'complete creation returns to Dashboard with full stops and reloads list',
    (tester) async {
      var saved = false;
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend((
        request,
      ) async {
        if (request.path == 'trips') {
          if (request.method == 'POST') {
            saved = true;
            return AuthTestBackend.json(jsonEncode(tripJson(1)), 201);
          }
          return AuthTestBackend.json(saved ? tripsJson() : emptyTripsJson);
        }
        return routeResponse(request);
      });
      await start(tester, fullApp: true);
      await tap(tester, key('dashboard-empty-create'));
      await enter(tester, 'create-trip-title', 'Podróż 1');
      await chooseDay(tester);
      await tap(tester, key('create-trip-save'));
      for (final (index, query) in [(0, 'Berlin'), (1, 'Vienna')]) {
        await reveal(tester, key('stage-place-$index'));
        await tester.enterText(key('stage-place-$index'), query);
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pumpAndSettle();
        await tap(
          tester,
          find.widgetWithText(
            TextButton,
            index == 0 ? berlin.formatted : vienna.formatted,
          ),
        );
      }
      await tap(tester, key('stage-mode-1-car'));
      await tap(tester, key('stage-preview'));
      await tap(tester, key('create-trip-save'));
      expect(key('dashboard'), findsOneWidget);
      expect(key('create-trip-page'), findsNothing);
      final body =
          backend.requests
                  .singleWhere((r) => r.path == 'trips' && r.method == 'POST')
                  .data
              as Map;
      expect(body['stops'], hasLength(2));
      expect(body['stops'][1]['transportModeId'], carMode.id);
      expect(body['startDate'], '2026-03-10T00:00:00.000Z');
      expect(backend.requests.last.method, 'GET');
    },
  );

  testWidgets(
    'point ordering and removal use stable identities and require new transport',
    (tester) async {
      await start(tester, draft: readyDraft());
      await calculate(tester);
      await tap(tester, key('stage-order-1'));
      await tester.tap(find.text('Przesuń w górę'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(key('stage-place-1')).decoration!.labelText,
        'Punkt 1',
      );
      expect(
        tester.widget<TextField>(key('stage-place-0')).controller!.text,
        'Berlin',
      );
      expect(key('stage-total'), findsNothing);
      await tap(tester, key('stage-preview'));
      expect(
        find.text('Wybierz środek transportu dla każdego odcinka.'),
        findsOneWidget,
      );
      await tap(tester, key('stage-remove-1'));
      expect(key('stage-place-1'), findsNothing);
      await tap(tester, key('stage-add'));
      expect(key('stage-place-2'), findsOneWidget);
    },
  );

  testWidgets('map preview returns to the intact draft and allows saving', (
    tester,
  ) async {
    await start(tester, draft: readyDraft());
    await calculate(tester);
    final previewRequests = backend.requests
        .where((r) => r.path == 'trips/route-preview')
        .length;
    await tap(tester, key('stage-show-map'));
    expect(find.text('Podgląd trasy'), findsOneWidget);
    expect(key('route-map-empty'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(key('stage-total'), findsOneWidget);
    expect(
      backend.requests.where((r) => r.path == 'trips/route-preview'),
      hasLength(previewRequests),
    );
    await tap(tester, key('create-trip-save'));
    final body =
        backend.requests.singleWhere((r) => r.path == 'trips').data as Map;
    expect(body['stops'][0]['longitude'], berlin.longitude);
    expect(body['stops'][1]['transportModeId'], carMode.id);
    expect(body.containsKey('routeGeometry'), isFalse);
    expect(find.text('Lista podróży'), findsOneWidget);
  });

  testWidgets(
    'full form fits duplicate suggestions above the keyboard and saves selected coordinates',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final payload = jsonDecode(placesJson(vienna)) as Map;
      final first = Map<String, dynamic>.from(payload['places'][0]);
      first.addAll({
        'name': 'Leśnica',
        'formatted': 'Leśnica, Wrocław, dolnośląskie, Polska',
        'externalPlaceId': 'one',
      });
      final second = Map<String, dynamic>.from(first)
        ..addAll({
          'formatted': 'Leśnica, powiat strzelecki, opolskie, Polska',
          'externalPlaceId': 'two',
          'latitude': 50.43,
        });
      payload['places'] = [first, second, first];
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (request) async => request.path == 'places/search'
            ? AuthTestBackend.json(jsonEncode(payload))
            : routeResponse(request),
      );
      await start(tester, draft: readyDraft());
      await tap(tester, key('create-trip-save'));
      await reveal(tester, key('stage-place-1'));
      await tester.enterText(key('stage-place-1'), 'legnica');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      await tap(
        tester,
        find.widgetWithText(TextButton, second['formatted'] as String),
      );
      expect(tester.takeException(), isNull);
      await tap(tester, key('stage-preview'));
      await tap(tester, key('create-trip-save'));
      final body =
          backend.requests.singleWhere((r) => r.path == 'trips').data as Map;
      expect(body['stops'][1]['externalPlaceId'], 'two');
      expect(body['stops'][1]['latitude'], 50.43);
      expect(find.text('Lista podróży'), findsOneWidget);
    },
  );

  testWidgets('small screen, keyboard and large text keep stages usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester, draft: readyDraft());
    await calculate(tester);
    expect(find.text('Powered by Geoapify'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

ResponseBody routeResponse(RequestOptions request) => AuthTestBackend.json(
  request.path == 'trips/transport-modes'
      ? transportJson()
      : request.path == 'places/search'
      ? placesJson(
          request.queryParameters['query'] == 'Vienna' ? vienna : berlin,
        )
      : request.path == 'trips/route-preview'
      ? previewJson()
      : '{}',
  request.path == 'trips' ? 201 : 200,
);
