import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/home/presentation/trip_details_page.dart';
import 'package:firefly_mobile/shared/maps/route_map.dart';
import 'package:firefly_mobile/shared/widgets/transport_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/trip_details_test_data.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  late Map<String, dynamic> payload;
  setUp(() async {
    payload = tripDetailsJson();
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async => AuthTestBackend.json(jsonEncode(payload)),
    );
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  Widget host({int index = 1}) => MaterialApp(
    theme: AppTheme.dark,
    home: TripDetailsPage(
      tripId: tripId(index),
      repository: deps.trips,
      mapSurfaceBuilder: (context, data, ready, error) {
        scheduleMicrotask(ready);
        return const ColoredBox(
          key: ValueKey('saved-trip-map'),
          color: Colors.black,
        );
      },
    ),
  );
  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      250,
      maxScrolls: 100,
      scrollable: find
          .descendant(
            of: key('trip-details-scroll-${tripId(1)}'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'loads saved geometry once and displays metadata, timeline and API distances',
    (tester) async {
      final pending = Completer<ResponseBody>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) => pending.future,
      );
      await tester.pumpWidget(host());
      await tester.pump();
      expect(key('trip-details-loading'), findsOneWidget);
      pending.complete(AuthTestBackend.json(jsonEncode(payload)));
      await tester.pumpAndSettle();
      final map = tester.widget<RouteMap>(find.byType(RouteMap));
      expect(map.data.legs, hasLength(2));
      expect(map.data.legs.last.transportCode, 'plane');
      expect(map.data.legs.first.geometry.lines.single, hasLength(3));
      expect(map.showPointNames, isFalse);
      expect(key('saved-trip-map'), findsOneWidget);
      await reveal(tester, key('trip-details-title'));
      expect(find.text('Podróż 1'), findsOneWidget);
      expect(find.text('05–10.03.2026'), findsOneWidget);
      expect(find.text('Opis zapisanej podróży.'), findsOneWidget);
      await reveal(tester, key('trip-stop-${tripId(102)}'));
      expect(find.text('Miejsce 2, pełna lokalizacja, Polska'), findsOneWidget);
      expect(find.text('Transport 2'), findsOneWidget);
      expect(find.text('12,5 km'), findsWidgets);
      await reveal(tester, key('trip-details-distance'));
      expect(find.text('25 km'), findsOneWidget);
      expect(backend.requests, hasLength(1));
      expect(backend.requests.single.method, 'GET');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'error can retry, while not found is distinct from an empty trip',
    (tester) async {
      var status = 503;
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) async => AuthTestBackend.json(
          status == 200 ? jsonEncode(payload) : '{}',
          status,
        ),
      );
      await start(tester);
      expect(key('trip-details-error'), findsOneWidget);
      status = 200;
      await tester.tap(key('trip-details-retry'));
      await tester.pumpAndSettle();
      expect(find.byType(RouteMap), findsOneWidget);
      expect(backend.requests, hasLength(2));
      status = 404;
      await tester.pumpWidget(host(index: 2));
      await tester.pumpAndSettle();
      expect(key('trip-details-not-found'), findsOneWidget);
      expect(key('trip-details-no-stops'), findsNothing);
      expect(key('trip-details-retry'), findsNothing);
    },
  );

  testWidgets(
    'old trip without points, description, dates and distance has explicit states',
    (tester) async {
      payload = tripDetailsJson(count: 0)
        ..addAll({
          'description': null,
          'startDate': null,
          'endDate': null,
          'totalDistanceMeters': null,
        });
      await start(tester);
      expect(key('route-map-empty'), findsOneWidget);
      await reveal(tester, key('trip-details-no-stops'));
      expect(find.text('Brak opisu podróży.'), findsOneWidget);
      expect(find.text('Daty nie zostały podane'), findsOneWidget);
      await reveal(tester, key('trip-details-distance'));
      expect(find.text('Dystans nieznany'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('broken geometry leaves metadata and timeline readable', (
    tester,
  ) async {
    payload['routeGeometry'] = 'broken';
    await start(tester);
    expect(key('route-map-empty'), findsOneWidget);
    await reveal(tester, key('trip-details-geometry-error'));
    await reveal(tester, key('trip-details-title'));
    expect(find.text('Podróż 1'), findsOneWidget);
    await reveal(tester, key('trip-stop-${tripId(102)}'));
    expect(key('trip-stop-${tripId(102)}'), findsOneWidget);
  });

  testWidgets('changing trip and disposing ignore late responses', (
    tester,
  ) async {
    final old = Completer<ResponseBody>(), last = Completer<ResponseBody>();
    deps.api.dio.httpClientAdapter = AuthTestBackend((request) async {
      if (request.path.endsWith(tripId(1))) return old.future;
      if (request.path.endsWith(tripId(3))) return last.future;
      return AuthTestBackend.json(
        jsonEncode(tripDetailsJson(index: 2, geometry: false)),
      );
    });
    await tester.pumpWidget(host());
    await tester.pump();
    await tester.pumpWidget(host(index: 2));
    await tester.pumpAndSettle();
    old.complete(AuthTestBackend.json(jsonEncode(payload)));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      key('trip-details-title'),
      250,
      scrollable: find
          .descendant(
            of: key('trip-details-scroll-${tripId(2)}'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Podróż 2'), findsOneWidget);
    expect(find.text('Podróż 1'), findsNothing);
    await tester.pumpWidget(host(index: 3));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    last.complete(AuthTestBackend.json(jsonEncode(tripDetailsJson(index: 3))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'all transport icons and long names fit a small screen with enlarged text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      payload = tripDetailsJson(count: 9);
      payload['title'] = 'Bardzo długa nazwa podróży na małym ekranie';
      for (final stop in payload['stops']) {
        stop['name'] = 'Leśnica';
        stop['locationName'] =
            'Leśnica, bardzo długa pełna lokalizacja miejscowości, Polska';
      }
      await start(tester);
      for (var i = 1; i <= 8; i++) {
        final icon = key('trip-transport-${tripId(100 + i)}');
        await reveal(tester, icon);
        expect(
          tester.widget<TransportIcon>(icon).code,
          ['car', 'plane', 'train', 'walk', 'bike', 'bus', 'ferry', 'other'][i -
              1],
        );
        expect(tester.takeException(), isNull);
      }
      await reveal(tester, key('trip-details-distance'));
      expect(find.text('100 km'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'map help is interactive and does not issue another API request',
    (tester) async {
      await start(tester);
      expect(
        find.descendant(
          of: find.byTooltip('Jak czytać trasę?'),
          matching: find.text('?'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Jak czytać trasę?'));
      await tester.pumpAndSettle();
      expect(find.text('Trasa podróży'), findsOneWidget);
      await tester.tap(find.text('Rozumiem'));
      await tester.pumpAndSettle();
      expect(find.text('Trasa podróży'), findsNothing);
      expect(backend.requests, hasLength(1));
    },
  );
}
