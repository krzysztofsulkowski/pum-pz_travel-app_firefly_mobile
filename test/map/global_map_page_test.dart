import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/router/app_routes.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/home/data/trip_details.dart';
import 'package:firefly_mobile/features/home/data/trip_draft.dart';
import 'package:firefly_mobile/features/map/presentation/map_page.dart';
import 'package:firefly_mobile/features/map/data/global_map_request.dart';
import 'package:firefly_mobile/shared/maps/route_map.dart';
import 'package:firefly_mobile/shared/maps/country_boundaries.dart';
import 'package:firefly_mobile/shared/maps/route_map_data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/global_map_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/country_boundaries_test_data.dart';

class _Surface extends StatefulWidget {
  const _Surface(this.data, this.ready, this.mounted);
  final RouteMapData data;
  final VoidCallback ready, mounted;
  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> {
  @override
  void initState() {
    super.initState();
    widget.mounted();
    scheduleMicrotask(widget.ready);
  }

  @override
  void didUpdateWidget(covariant _Surface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.data, widget.data)) {
      scheduleMicrotask(widget.ready);
    }
  }

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Colors.black, key: ValueKey('map-renderer'));
}

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  late List<Map<String, dynamic>> records;
  var status = 200, mounts = 0;
  Future<ResponseBody> respond(RequestOptions r) async {
    if (r.method != 'GET') return AuthTestBackend.json('{}');
    if (status != 200) return AuthTestBackend.json('{}', status);
    if (r.path == 'trips') {
      return AuthTestBackend.json(
        globalList(
          records,
          page: r.queryParameters['page'],
          pageSize: r.queryParameters['pageSize'],
        ),
      );
    }
    return AuthTestBackend.json(
      jsonEncode(records.singleWhere((t) => t['id'] == r.path.split('/').last)),
    );
  }

  setUp(() async {
    records = [
      globalTrip(1),
      globalTrip(2, year: 2025),
      globalTrip(3, year: null),
    ];
    status = 200;
    mounts = 0;
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(respond);
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  Future<void> start(
    WidgetTester tester, {
    CountryBoundariesLoader? loadBoundaries,
    GlobalMapRequest? request,
  }) async {
    final router = GoRouter(
      initialLocation: AppRoutes.map,
      routes: [
        GoRoute(
          path: AppRoutes.map,
          builder: (_, state) => Scaffold(
            body: MapPage(
              repository: deps.trips,
              session: deps.session,
              request: state.extra is GlobalMapRequest
                  ? state.extra as GlobalMapRequest
                  : request,
              loadBoundaries:
                  loadBoundaries ??
                  () async => CountryBoundaries.fromJson(boundaryFixture()),
              surfaceBuilder: (_, data, ready, error) =>
                  _Surface(data, ready, () => mounts++),
            ),
          ),
        ),
        GoRoute(
          path: '/trips/:tripId',
          builder: (_, state) => Scaffold(
            appBar: AppBar(),
            body: Text('Wybrano ${state.pathParameters['tripId']}'),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
    );
    await tester.pumpAndSettle();
  }

  RouteMap map(WidgetTester tester) =>
      tester.widget<RouteMap>(key('global-map-surface'));
  Future<void> year(WidgetTester tester, String text) async {
    await Scrollable.ensureVisible(tester.element(key('global-map-year')));
    await tester.pumpAndSettle();
    await tester.tap(key('global-map-year'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      200,
      maxScrolls: 100,
      scrollable: find
          .descendant(
            of: key('global-map-panel'),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> layer(WidgetTester tester, bool countries) async {
    final target = key(countries ? 'map-layer-countries' : 'map-layer-trips');
    await Scrollable.ensureVisible(tester.element(target));
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Map<String, bool> overlayStatuses(WidgetTester tester) => {
    for (final feature in map(tester).countryOverlay!.source['features'])
      feature['properties']['code'] as String:
          feature['properties']['transit'] as bool,
  };

  testWidgets(
    'layers reuse the map and API snapshot, lazy boundaries load only once',
    (tester) async {
      var loads = 0;
      await start(
        tester,
        loadBoundaries: () async {
          loads++;
          return CountryBoundaries.fromJson(boundaryFixture());
        },
      );
      final original = map(tester).data;
      final surface = tester.state(find.byType(_Surface));
      final requests = backend.requests.length;
      expect(loads, 0);
      for (var i = 0; i < 3; i++) {
        await layer(tester, true);
        expect(map(tester).showCountries, isTrue);
        expect(map(tester).data, same(original));
        expect(tester.state(find.byType(_Surface)), same(surface));
        expect(key('country-map-legend'), findsOneWidget);
        await layer(tester, false);
        expect(map(tester).showCountries, isFalse);
        expect(map(tester).countryOverlay, isNull);
      }
      expect(loads, 1);
      expect(backend.requests, hasLength(requests));
      expect(mounts, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'country colors follow authoritative metadata and year, visited wins over transit',
    (tester) async {
      records = [
        globalTrip(1, year: 2025, endYear: 2026)
          ..['countries'] = [
            {
              'countryCode': 'DE',
              'countryName': 'Niemcy',
              'isTransitOnly': true,
            },
          ],
        globalTrip(2)
          ..['countries'] = [
            {
              'countryCode': 'DE',
              'countryName': 'Niemcy',
              'isTransitOnly': false,
            },
            {
              'countryCode': 'PL',
              'countryName': 'Polska',
              'isTransitOnly': false,
            },
          ],
        globalTrip(3, year: null)
          ..['countries'] = [
            {'countryCode': 'CY', 'countryName': 'Cypr', 'isTransitOnly': true},
          ],
      ];
      await start(tester);
      await layer(tester, true);
      final requests = backend.requests.length;
      expect(overlayStatuses(tester), {'DE': false, 'PL': false, 'CY': true});
      await year(tester, '2025');
      expect(overlayStatuses(tester), {'DE': true});
      await year(tester, '2026');
      expect(overlayStatuses(tester), {'DE': false, 'PL': false});
      await year(tester, 'Wszystkie');
      expect(overlayStatuses(tester)['CY'], isTrue);
      expect(backend.requests, hasLength(requests));
      expect(mounts, 1);
    },
  );

  testWidgets(
    'empty and unmatched API countries have distinct explanations without inferring stops',
    (tester) async {
      records = [globalTrip(1)..['countries'] = []];
      await start(tester);
      await layer(tester, true);
      expect(key('global-map-no-countries'), findsOneWidget);
      expect(overlayStatuses(tester), isEmpty);
      expect(map(tester).data.points, isNotEmpty);
      records[0]['countries'] = [
        {
          'countryCode': 'ZZ',
          'countryName': 'Nieznany',
          'isTransitOnly': false,
        },
      ];
      records[0]['updatedAt'] = '2026-03-10T12:00:00Z';
      await tester.tap(key('global-map-refresh'));
      await tester.pumpAndSettle();
      expect(key('country-boundaries-missing'), findsOneWidget);
      await reveal(tester, key('global-country-ZZ'));
      expect(find.text('Nieznany'), findsOneWidget);
      expect(overlayStatuses(tester), isEmpty);
    },
  );

  testWidgets(
    'local boundary failure can retry without API reload and late asset completion is safe',
    (tester) async {
      var loads = 0;
      final pending = Completer<CountryBoundaries>();
      await start(
        tester,
        loadBoundaries: () async {
          if (++loads == 1) throw const FormatException('bad asset');
          return pending.future;
        },
      );
      final requests = backend.requests.length;
      await layer(tester, true);
      expect(key('country-boundaries-error'), findsOneWidget);
      await tester.tap(key('country-boundaries-retry'));
      await tester.pump();
      expect(key('country-boundaries-loading'), findsOneWidget);
      // A continuous progress indicator cannot settle before the asset completes.
      await tester.tap(key('map-layer-trips'));
      await tester.pump();
      expect(map(tester).showCountries, isFalse);
      pending.complete(CountryBoundaries.fromJson(boundaryFixture()));
      await tester.pumpAndSettle();
      await layer(tester, true);
      expect(key('country-boundaries-error'), findsNothing);
      expect(loads, 2);
      expect(backend.requests, hasLength(requests));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'country overlay refreshes on successful trip deletion without rebuilding the map',
    (tester) async {
      records = [
        globalTrip(1)
          ..['countries'] = [
            {
              'countryCode': 'CY',
              'countryName': 'Cypr',
              'isTransitOnly': false,
            },
          ],
      ];
      await start(tester);
      await layer(tester, true);
      expect(overlayStatuses(tester), {'CY': false});
      records.clear();
      final deleted = deps.trips.delete(tripId(1));
      await tester.pumpAndSettle();
      await deleted;
      expect(overlayStatuses(tester), isEmpty);
      expect(key('global-map-no-countries'), findsOneWidget);
      expect(mounts, 1);
    },
  );

  testWidgets('disposing the map ignores a pending boundary load', (
    tester,
  ) async {
    final pending = Completer<CountryBoundaries>();
    await start(tester, loadBoundaries: () => pending.future);
    await tester.tap(key('map-layer-countries'));
    await tester.pump();
    expect(key('country-boundaries-loading'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    pending.complete(CountryBoundaries.fromJson(boundaryFixture()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('country help, attributions and large text fit a small screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester);
    await layer(tester, true);
    await tester.tap(find.byTooltip('O mapie podróży'));
    await tester.pumpAndSettle();
    expect(find.text('LEGENDA'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(key('country-legend-close'));
    await tester.pumpAndSettle();
    await tester.tap(key('global-map-credits'));
    await tester.pumpAndSettle();
    expect(find.text('Made with Natural Earth'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'all routes and points render and year changes reuse data and the mounted map',
    (tester) async {
      await start(tester);
      expect(map(tester).data.legs, hasLength(3));
      expect(map(tester).data.points, hasLength(6));
      expect(
        map(tester).data.pointSource['features'].map((p) => p['id']).toSet(),
        hasLength(6),
      );
      final count = backend.requests.length, created = mounts;
      await year(tester, '2025');
      expect(map(tester).data.legs, hasLength(1));
      expect(map(tester).data.points.first.tripId, tripId(2));
      await year(tester, '2026');
      await year(tester, 'Wszystkie');
      expect(map(tester).data.legs, hasLength(3));
      expect(backend.requests, hasLength(count));
      expect(mounts, created);
      expect(find.textContaining('OpenFreeMap ·'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'statistics navigation applies year and countries after data loads, including repeated requests',
    (tester) async {
      await start(
        tester,
        request: GlobalMapRequest(countries: true, year: 2025),
      );
      expect(map(tester).showCountries, isTrue);
      expect(map(tester).data.points.first.tripId, tripId(2));
      await year(tester, '2026');
      final router = GoRouter.of(tester.element(key('global-map-page')));
      router.go('/map', extra: GlobalMapRequest(countries: false, year: 2025));
      await tester.pumpAndSettle();
      expect(map(tester).showCountries, isFalse);
      expect(map(tester).data.points.first.tripId, tripId(2));
      expect(mounts, 1);
    },
  );

  testWidgets(
    'navigation to a removed year falls back to all available trips',
    (tester) async {
      await start(
        tester,
        request: GlobalMapRequest(countries: false, year: 1900),
      );
      expect(map(tester).data.points, hasLength(6));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'empty and legacy trips keep a world map with distinct explanations',
    (tester) async {
      records = [];
      await start(tester);
      expect(key('global-map-empty'), findsOneWidget);
      expect(key('map-renderer'), findsOneWidget);
      expect(map(tester).immersive, isTrue);
      records = [globalTrip(1, count: 0, year: null)];
      await tester.tap(key('global-map-refresh'));
      await tester.pumpAndSettle();
      expect(key('global-map-empty'), findsNothing);
      expect(key('global-map-no-geometry'), findsOneWidget);
      expect(map(tester).data.points, isEmpty);
      expect(key('map-renderer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'loading and API errors do not claim the map is empty; retry recovers',
    (tester) async {
      status = 503;
      await start(tester);
      expect(key('global-map-error'), findsOneWidget);
      expect(key('global-map-empty'), findsNothing);
      status = 200;
      await tester.tap(key('global-map-retry'));
      await tester.pumpAndSettle();
      expect(map(tester).data.legs, hasLength(3));
      final previous = map(tester).data;
      status = 500;
      await tester.tap(key('global-map-refresh'));
      await tester.pumpAndSettle();
      expect(key('global-map-error'), findsOneWidget);
      expect(identical(map(tester).data, previous), isTrue);
      expect(find.text('Widoczne są ostatnio pobrane dane.'), findsOneWidget);
    },
  );

  testWidgets('malformed geometry retains stops and exposes a warning', (
    tester,
  ) async {
    records = [globalTrip(1)..['routeGeometry'] = 'broken'];
    await start(tester);
    expect(map(tester).data.points, hasLength(2));
    expect(map(tester).data.legs, isEmpty);
    expect(key('global-map-missing-geometry'), findsOneWidget);
  });

  testWidgets(
    'a card opens the selected trip and returning does not reload cached data',
    (tester) async {
      await start(tester);
      final count = backend.requests.length;
      final card = key('global-trip-open-${tripId(2)}');
      await reveal(tester, card);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.text('Wybrano ${tripId(2)}'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(key('global-map-page'), findsOneWidget);
      expect(backend.requests, hasLength(count));
    },
  );

  testWidgets(
    'dragging the panel resizes the map without replacing its renderer',
    (tester) async {
      await start(tester);
      final before = map(tester).height, created = mounts;
      await tester.drag(find.text('podróże'), const Offset(0, 160));
      await tester.pumpAndSettle();
      expect(map(tester).height, greaterThan(before));
      expect(mounts, created);
      await tester.drag(find.text('podróże'), const Offset(0, -220));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('map credits stay accessible when the panel is collapsed', (
    tester,
  ) async {
    await start(tester);
    final count = backend.requests.length;
    await tester.drag(find.text('podróże'), const Offset(0, 180));
    await tester.pumpAndSettle();
    await tester.tap(key('global-map-credits'));
    await tester.pumpAndSettle();
    expect(find.text('Źródła mapy i trasy'), findsOneWidget);
    expect(find.text('Powered by Geoapify'), findsWidgets);
    await tester.tap(find.text('ZAMKNIJ'));
    await tester.pumpAndSettle();
    expect(backend.requests, hasLength(count));
  });

  testWidgets(
    'small screen, large text, year filtering and help remain usable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      await year(tester, '2025');
      await tester.tap(find.byTooltip('O mapie podróży'));
      await tester.pumpAndSettle();
      expect(find.text('Mapa podróży'), findsOneWidget);
      await tester.tap(find.text('ROZUMIEM'));
      await tester.pumpAndSettle();
      await reveal(tester, key('global-trip-${tripId(2)}'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'app loads the global data lazily and refreshes after edits while the map tab is inactive',
    (tester) async {
      await tester.pumpWidget(FireflyApp(dependencies: deps));
      await tester.pumpAndSettle();
      expect(backend.requests.where((r) => r.path != 'trips'), isEmpty);
      await tester.tap(key('tab-map'));
      await tester.pumpAndSettle();
      expect(key('global-map-page'), findsOneWidget);
      expect(backend.requests.where((r) => r.path != 'trips'), hasLength(3));
      await tester.tap(key('tab-home'));
      await tester.pumpAndSettle();
      records[0]['title'] = 'Zmieniona podróż';
      await tester.runAsync(
        () => deps.trips.update(
          tripId(1),
          TripDraft.fromDetails(TripDetails.fromJson(records[0])),
        ),
      );
      final requests = backend.requests.length;
      await tester.pumpAndSettle();
      expect(backend.requests, hasLength(requests));
      await tester.tap(key('tab-map'));
      await tester.pumpAndSettle();
      expect(backend.requests.length, requests + 2);
      await reveal(tester, key('global-trip-${tripId(1)}'));
      expect(find.text('Zmieniona podróż'), findsOneWidget);
    },
  );
}
