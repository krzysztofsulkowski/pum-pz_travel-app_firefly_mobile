import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/router/app_routes.dart';
import 'package:firefly_mobile/app/theme/app_theme.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/home/presentation/edit_trip_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/edit_trip_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/trip_stages_test_data.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  late Map<String, dynamic> saved;
  var rejectSave = false, loadStatus = 200;
  setUp(() async {
    saved = editableTripJson()..['routeGeometry'] = null;
    rejectSave = false;
    loadStatus = 200;
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    await deps.session.signIn(testTokens());
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  Future<ResponseBody> respond(RequestOptions r) async {
    if (r.method == 'PUT') {
      if (rejectSave) return AuthTestBackend.json('{}', 503);
      for (final name in ['title', 'description', 'startDate', 'endDate']) {
        saved[name] = r.data[name];
      }
      return AuthTestBackend.json(jsonEncode(saved));
    }
    if (r.path == 'trips') {
      final body = jsonDecode(tripsJson()) as Map;
      body['items'][0]['title'] = saved['title'];
      return AuthTestBackend.json(jsonEncode(body));
    }
    if (r.path == 'trips/transport-modes') {
      return AuthTestBackend.json(transportJson());
    }
    if (r.path == 'trips/route-preview') {
      return AuthTestBackend.json(
        previewJson(count: (r.data['stops'] as List).length),
      );
    }
    if (r.path == 'places/search') {
      return AuthTestBackend.json(
        placesJson(r.queryParameters['query'] == 'Berlin' ? berlin : vienna),
      );
    }
    return AuthTestBackend.json(
      loadStatus == 200 ? jsonEncode(saved) : '{}',
      loadStatus,
    );
  }

  Future<void> start(WidgetTester tester, {bool fullApp = false}) async {
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(respond);
    if (fullApp) {
      await tester.pumpWidget(FireflyApp(dependencies: deps));
    } else {
      final router = GoRouter(
        initialLocation: AppRoutes.editTrip(tripId(1)),
        routes: [
          GoRoute(
            path: '/trips/:tripId/edit',
            builder: (_, state) => EditTripPage(
              tripId: state.pathParameters['tripId']!,
              repository: deps.trips,
            ),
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

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    if (finder.evaluate().isEmpty) {
      final details = key('trip-details-scroll-${tripId(1)}');
      final container = details.evaluate().isNotEmpty
          ? details
          : key('dashboard-scroll');
      await tester.scrollUntilVisible(
        finder,
        250,
        maxScrolls: 100,
        scrollable: find
            .descendant(of: container, matching: find.byType(Scrollable))
            .first,
      );
    }
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await reveal(tester, finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> title(WidgetTester tester, String text) async {
    await reveal(tester, key('create-trip-title'));
    await tester.enterText(key('create-trip-title'), text);
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) =>
      tap(tester, key('create-trip-save'));
  Future<void> calculate(WidgetTester tester) =>
      tap(tester, key('stage-preview'));
  Map savedBody() =>
      backend.requests.lastWhere((r) => r.method == 'PUT').data as Map;

  testWidgets(
    'prefills the shared form and submits complete data only after route calculation',
    (tester) async {
      await start(tester);
      expect(
        tester.widget<TextFormField>(key('create-trip-title')).controller!.text,
        'Podróż 1',
      );
      await title(tester, 'Zmieniona podróż');
      await next(tester);
      expect(
        tester.widget<TextField>(key('stage-place-0')).controller!.text,
        'Miejsce 0',
      );
      expect(
        tester.widget<TextField>(key('stage-place-2')).controller!.text,
        'Miejsce 2',
      );
      expect(backend.requests.where((r) => r.path == 'places/search'), isEmpty);
      await next(tester);
      expect(
        find.text('Oblicz trasę przed zapisaniem podróży.'),
        findsOneWidget,
      );
      expect(backend.requests.where((r) => r.method == 'PUT'), isEmpty);
      await calculate(tester);
      await next(tester);
      expect(find.text('Lista podróży'), findsOneWidget);
      final body = savedBody();
      expect(body['title'], 'Zmieniona podróż');
      expect((body['stops'] as List).map((s) => s['id']), [
        tripId(100),
        tripId(101),
        tripId(102),
      ]);
      expect(body['stops'][1]['description'], 'Opis punktu 1');
      expect(body['stops'][2]['transportModeId'], planeMode.id);
      expect(
        backend.requests.where((r) => r.method == 'POST' && r.path == 'trips'),
        isEmpty,
      );
    },
  );

  testWidgets(
    'back between steps retains changes and cancelling never sends PUT',
    (tester) async {
      await start(tester);
      await title(tester, 'Niezapisana');
      await next(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await reveal(tester, key('create-trip-title'));
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: key('create-trip-title'),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        'Niezapisana',
      );
      await tap(tester, key('create-trip-cancel'));
      expect(find.text('Lista podróży'), findsOneWidget);
      expect(backend.requests.where((r) => r.method != 'GET'), isEmpty);
      expect(saved['title'], 'Podróż 1');
    },
  );

  testWidgets(
    'legacy trip without points or dates saves without invented values or a route request',
    (tester) async {
      saved = editableTripJson(count: 0)
        ..addAll({'startDate': null, 'endDate': null});
      await start(tester);
      await title(tester, 'Starsza podróż');
      await next(tester);
      expect(key('stage-place-0'), findsNothing);
      await next(tester);
      expect(savedBody()['stops'], isEmpty);
      expect(savedBody()['startDate'], isNull);
      expect(savedBody()['endDate'], isNull);
      expect(
        backend.requests.where((r) => r.path == 'trips/route-preview'),
        isEmpty,
      );
    },
  );

  testWidgets(
    'partial dates are displayed and preserved; clearing dates sends explicit nulls',
    (tester) async {
      saved = editableTripJson(count: 0)..['endDate'] = null;
      await start(tester);
      await reveal(tester, key('create-trip-start'));
      expect(find.text('05.03.2026'), findsOneWidget);
      expect(find.text('Do'), findsOneWidget);
      await tap(tester, key('edit-trip-clear-dates'));
      await next(tester);
      await next(tester);
      expect(savedBody()['startDate'], isNull);
      expect(savedBody()['endDate'], isNull);
    },
  );

  testWidgets('shared date picker changes a saved range', (tester) async {
    saved = editableTripJson(count: 0);
    await start(tester);
    await tap(tester, key('create-trip-calendar'));
    await tap(tester, key('trip-date-input-mode'));
    final fields = find.descendant(
      of: find.byType(DateRangePickerDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), '11.03.2026');
    await tester.enterText(fields.at(1), '12.03.2026');
    await tap(tester, find.text('ZATWIERDŹ').last);
    await next(tester);
    await next(tester);
    expect(savedBody()['startDate'], '2026-03-11T00:00:00.000Z');
    expect(savedBody()['endDate'], '2026-03-12T00:00:00.000Z');
  });

  testWidgets(
    'reorder, removal and adding require new transport and preview while preserving saved IDs',
    (tester) async {
      await start(tester);
      await next(tester);
      await calculate(tester);
      await tap(tester, key('stage-order-2'));
      await tap(tester, find.text('Przesuń w górę'));
      expect(key('stage-total'), findsNothing);
      await tap(tester, key('stage-remove-0'));
      await tap(tester, key('stage-mode-1-car'));
      await tap(tester, key('stage-add'));
      await reveal(tester, key('stage-place-3'));
      await tester.enterText(key('stage-place-3'), 'Vienna');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(TextButton, vienna.formatted));
      await tap(tester, key('stage-mode-3-plane'));
      await calculate(tester);
      await next(tester);
      final stops = savedBody()['stops'] as List;
      expect(stops.map((s) => s['id']), [tripId(102), tripId(101), null]);
      expect(stops[0]['description'], 'Opis punktu 2');
      expect(stops[1]['description'], 'Opis punktu 1');
      expect(stops[2]['latitude'], vienna.latitude);
      expect(stops[0]['transportModeId'], isNull);
    },
  );

  testWidgets('failed PUT preserves form and supports explicit retry', (
    tester,
  ) async {
    rejectSave = true;
    await start(tester);
    await title(tester, 'Do ponowienia');
    await next(tester);
    await calculate(tester);
    await next(tester);
    expect(key('edit-trip-page'), findsOneWidget);
    expect(key('create-trip-error'), findsOneWidget);
    rejectSave = false;
    await next(tester);
    expect(savedBody()['title'], 'Do ponowienia');
    expect(backend.requests.where((r) => r.method == 'PUT'), hasLength(2));
  });

  testWidgets(
    'pending PUT blocks duplicate save, cancellation and system back',
    (tester) async {
      await start(tester);
      await next(tester);
      await calculate(tester);
      final pending = Completer<ResponseBody>();
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (r) => r.method == 'PUT' ? pending.future : respond(r),
      );
      await tester.tap(key('create-trip-save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.widget<TextButton>(key('create-trip-cancel')).onPressed,
        isNull,
      );
      expect(
        tester.widget<FilledButton>(key('create-trip-save')).onPressed,
        isNull,
      );
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(key('edit-trip-page'), findsOneWidget);
      expect(backend.requests.where((r) => r.method == 'PUT'), hasLength(1));
      pending.complete(AuthTestBackend.json(jsonEncode(saved)));
      await tester.pumpAndSettle();
      expect(find.text('Lista podróży'), findsOneWidget);
    },
  );

  testWidgets(
    'loading failure retries and 404 never opens an empty edit form',
    (tester) async {
      loadStatus = 503;
      await start(tester);
      expect(key('edit-trip-load-error'), findsOneWidget);
      expect(key('edit-trip-page'), findsNothing);
      loadStatus = 200;
      await tap(tester, key('edit-trip-retry'));
      expect(key('edit-trip-page'), findsOneWidget);
      await tap(tester, key('create-trip-cancel'));
      loadStatus = 404;
      GoRouter.of(tester.element(find.text('Lista podróży')))
          .go(AppRoutes.editTrip(tripId(1)));
      await tester.pumpAndSettle();
      expect(key('edit-trip-not-found'), findsOneWidget);
      expect(key('edit-trip-retry'), findsNothing);
      expect(backend.requests.where((r) => r.method != 'GET'), isEmpty);
    },
  );

  testWidgets('late loads do not overwrite a different trip or disposed form', (
    tester,
  ) async {
    final old = Completer<ResponseBody>(), last = Completer<ResponseBody>();
    deps.api.dio.httpClientAdapter = AuthTestBackend((r) async {
      if (r.path.endsWith(tripId(1))) return old.future;
      if (r.path.endsWith(tripId(3))) return last.future;
      return AuthTestBackend.json(jsonEncode(editableTripJson(index: 2)));
    });
    Widget host(int id) => MaterialApp(
      theme: AppTheme.dark,
      home: EditTripPage(tripId: tripId(id), repository: deps.trips),
    );
    await tester.pumpWidget(host(1));
    await tester.pump();
    expect(key('edit-trip-loading'), findsOneWidget);
    await tester.pumpWidget(host(2));
    await tester.pumpAndSettle();
    old.complete(AuthTestBackend.json(jsonEncode(saved)));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: key('create-trip-title'),
              matching: find.byType(TextField),
            ),
          )
          .controller!
          .text,
      'Podróż 2',
    );
    await tester.pumpWidget(host(3));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    last.complete(AuthTestBackend.json(jsonEncode(editableTripJson(index: 3))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dashboard edit refreshes the list after save', (tester) async {
    saved = editableTripJson(count: 0);
    await start(tester, fullApp: true);
    await tap(tester, key('trip-menu-${tripId(1)}'));
    await tap(tester, key('trip-menu-edit'));
    await title(tester, 'Odświeżona');
    await next(tester);
    await next(tester);
    expect(key('dashboard'), findsOneWidget);
    await reveal(tester, key('trip-${tripId(1)}'));
    expect(find.text('Odświeżona'), findsOneWidget);
    expect(
      backend.requests.where((r) => r.path == 'trips' && r.method == 'GET'),
      hasLength(2),
    );
  });

  testWidgets(
    'details edit refreshes details and propagates save through Android back to Dashboard',
    (tester) async {
      saved = editableTripJson(count: 0);
      await start(tester, fullApp: true);
      await tap(tester, key('trip-${tripId(1)}'));
      await tap(tester, key('trip-details-edit'));
      await title(tester, 'Po edycji');
      await next(tester);
      await next(tester);
      expect(key('trip-details-page'), findsOneWidget);
      await reveal(tester, key('trip-details-title'));
      expect(find.text('Po edycji'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(key('dashboard'), findsOneWidget);
      await reveal(tester, key('trip-${tripId(1)}'));
      expect(find.text('Po edycji'), findsOneWidget);
      expect(
        backend.requests.where((r) => r.path == 'trips' && r.method == 'GET'),
        hasLength(2),
      );
      expect(
        backend.requests.where(
          (r) => r.path == 'trips/${tripId(1)}' && r.method == 'GET',
        ),
        hasLength(3),
      );
    },
  );

  testWidgets(
    'small screen and keyboard keep saved points and controls usable with large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 230);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      await next(tester);
      await reveal(tester, key('stage-place-2'));
      expect(tester.takeException(), isNull);
      await calculate(tester);
      await next(tester);
      expect(find.text('Lista podróży'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
