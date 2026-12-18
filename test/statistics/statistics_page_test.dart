import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/map/data/global_map_request.dart';
import 'package:firefly_mobile/features/statistics/presentation/statistics_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/global_map_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/statistics_test_data.dart';
import '../support/test_tokens.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  var status = 200, trips = 3;
  var distance = 999.75;
  var onlyPast = false;
  Completer<ResponseBody>? pending;
  setUp(() async {
    status = 200;
    trips = 3;
    distance = 999.75;
    onlyPast = false;
    pending = null;
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend((r) async {
      if (r.method != 'GET') return AuthTestBackend.json('{}');
      if (r.path == 'trips/statistics') {
        if (pending != null) return pending!.future;
        return AuthTestBackend.json(
          jsonEncode(
            statisticsJson(
              year: r.queryParameters['year'],
              trips: trips,
              distance: distance,
            ),
          ),
          status,
        );
      }
      return AuthTestBackend.json(
        globalList([
          globalTrip(1, year: 2025, endYear: onlyPast ? 2025 : 2026),
        ]),
      );
    });
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  Future<void> start(WidgetTester tester, {bool settle = true}) async {
    final router = GoRouter(
      initialLocation: '/statistics',
      routes: [
        GoRoute(
          path: '/statistics',
          builder: (_, state) => Scaffold(
            body: StatisticsPage(repository: deps.trips, session: deps.session),
          ),
        ),
        GoRoute(
          path: '/map',
          builder: (_, state) {
            final request = state.extra as GlobalMapRequest;
            return Scaffold(
              body: Text('Mapa ${request.countries} ${request.year}'),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 250, maxScrolls: 50);
    await tester.pumpAndSettle();
  }

  Future<void> selectYear(WidgetTester tester, String label) async {
    await tester.ensureVisible(key('statistics-year'));
    await tester.pumpAndSettle();
    await tester.tap(key('statistics-year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  String text(WidgetTester tester, String name) =>
      tester.widget<Text>(key(name)).data!;

  testWidgets(
    'renders API counters and transport values, preserving kilometers rather than recomputing them',
    (tester) async {
      await start(tester);
      expect(text(tester, 'statistics-trips'), '3');
      expect(text(tester, 'statistics-countries'), '2');
      await reveal(tester, key('statistics-distance'));
      expect(text(tester, 'statistics-distance'), '999,8 km');
      await reveal(tester, key('statistics-transport-car'));
      expect(text(tester, 'statistics-transport-car'), '100 km');
      expect(text(tester, 'statistics-transport-plane'), '0 km');
      await reveal(tester, key('statistics-places'));
      expect(text(tester, 'statistics-places'), '8');
      expect(
        backend.requests.every(
          (r) => r.path == 'trips/statistics' || r.path == 'trips',
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'year and history filter send API scopes and reuse previously loaded values',
    (tester) async {
      await start(tester);
      await selectYear(tester, 'Wybrany rok: 2026');
      expect(
        backend.requests
            .where((r) => r.path == 'trips/statistics')
            .last
            .queryParameters,
        {'year': 2026},
      );
      final count = backend.requests.length;
      await selectYear(tester, 'Cała historia');
      expect(backend.requests, hasLength(count));
      expect(text(tester, 'statistics-trips'), '3');
    },
  );

  testWidgets(
    'loading and API errors do not display fabricated zeros; retry restores API values',
    (tester) async {
      pending = Completer<ResponseBody>();
      await start(tester, settle: false);
      expect(key('statistics-loading'), findsOneWidget);
      expect(key('statistics-trips'), findsNothing);
      for (
        var i = 0;
        i < 10 && !backend.requests.any((r) => r.path == 'trips/statistics');
        i++
      ) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(backend.requests.any((r) => r.path == 'trips/statistics'), isTrue);
      final request = pending!;
      pending = null;
      request.complete(AuthTestBackend.json('{}', 404));
      await tester.pumpAndSettle();
      expect(key('statistics-error'), findsOneWidget);
      expect(key('statistics-empty'), findsNothing);
      expect(key('statistics-trips'), findsNothing);
      await tester.tap(key('statistics-retry'));
      await tester.pumpAndSettle();
      expect(text(tester, 'statistics-trips'), '3');
      status = 503;
      await tester.tap(key('statistics-refresh'));
      await tester.pumpAndSettle();
      expect(text(tester, 'statistics-trips'), '3');
      expect(
        find.text('Widoczne są ostatnio pobrane dane dla tego zakresu.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'empty API data is distinct from failure and remains scrollable',
    (tester) async {
      trips = 0;
      await start(tester);
      expect(key('statistics-empty'), findsOneWidget);
      expect(text(tester, 'statistics-trips'), '0');
      expect(key('statistics-error'), findsNothing);
      await reveal(tester, key('statistics-places'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'map actions retain the selected scope and choose the existing countries or trips layer',
    (tester) async {
      await start(tester);
      await selectYear(tester, 'Wybrany rok: 2025');
      await reveal(tester, key('statistics-open-countries'));
      await tester.tap(key('statistics-open-countries'));
      await tester.pumpAndSettle();
      expect(find.text('Mapa true 2025'), findsOneWidget);
    },
  );

  testWidgets('trip list action opens the existing map for all history', (
    tester,
  ) async {
    await start(tester);
    await reveal(tester, key('statistics-open-trips'));
    await tester.tap(key('statistics-open-trips'));
    await tester.pumpAndSettle();
    expect(find.text('Mapa false null'), findsOneWidget);
  });

  testWidgets(
    'successful trip mutations refresh API metrics while the statistics screen is active',
    (tester) async {
      await start(tester);
      trips = 7;
      final operation = deps.trips.delete(tripId(1));
      await tester.pumpAndSettle();
      await operation;
      expect(text(tester, 'statistics-trips'), '7');
    },
  );

  testWidgets(
    'long API values and a small screen with enlarged text do not overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      trips = 123456789;
      distance = 123456789.5;
      await start(tester);
      await selectYear(tester, 'Wybrany rok: 2026');
      await reveal(tester, key('statistics-transport-other'));
      await reveal(tester, key('statistics-places'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the real app loads statistics lazily and refreshes after a mutation on another tab',
    (tester) async {
      await tester.pumpWidget(FireflyApp(dependencies: deps));
      await tester.pumpAndSettle();
      expect(
        backend.requests.where((r) => r.path == 'trips/statistics'),
        isEmpty,
      );
      await tester.tap(key('tab-statistics'));
      await tester.pumpAndSettle();
      expect(text(tester, 'statistics-trips'), '3');
      await tester.tap(key('tab-home'));
      await tester.pumpAndSettle();
      final before = backend.requests
          .where((r) => r.path == 'trips/statistics')
          .length;
      trips = 11;
      final deleted = deps.trips.delete(tripId(1));
      await tester.pumpAndSettle();
      await deleted;
      expect(
        backend.requests.where((r) => r.path == 'trips/statistics'),
        hasLength(before),
      );
      await tester.tap(key('tab-statistics'));
      await tester.pumpAndSettle();
      expect(text(tester, 'statistics-trips'), '11');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a removed year stays valid in the selector until its pending response finishes',
    (tester) async {
      await start(tester);
      await selectYear(tester, 'Wybrany rok: 2026');
      onlyPast = true;
      pending = Completer<ResponseBody>();
      await tester.tap(key('statistics-refresh'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(tester.takeException(), isNull);
      expect(key('statistics-loading'), findsOneWidget);
      final response = pending!;
      pending = null;
      response.complete(
        AuthTestBackend.json(jsonEncode(statisticsJson(year: 2026, trips: 0))),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<DropdownButton<int>>(key('statistics-year')).value,
        0,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
