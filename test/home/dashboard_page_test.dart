import 'dart:convert';

import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/router/app_routes.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/home/presentation/trip_destination_page.dart';
import 'package:firefly_mobile/features/home/presentation/trip_details_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';
import '../support/trip_details_test_data.dart';

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  var body = emptyTripsJson;
  var rejectDelete = false;
  var rejectList = false;
  setUp(() {
    body = emptyTripsJson;
    rejectDelete = rejectList = false;
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend((request) async {
      if (request.method == 'GET' && request.path == 'trips/${tripId(1)}') {
        return AuthTestBackend.json(
          jsonEncode(tripDetailsJson(geometry: false)),
        );
      }
      if (request.method == 'DELETE') {
        if (rejectDelete) {
          return AuthTestBackend.json(
            '{"detail":"Nie można usunąć podróży."}',
            403,
          );
        }
        body = emptyTripsJson;
        return AuthTestBackend.json('');
      }
      return rejectList
          ? AuthTestBackend.json('{}', 500)
          : AuthTestBackend.json(body);
    });
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  Future<void> start(WidgetTester tester) async {
    await deps.session.signIn(testTokens());
    await tester.pumpWidget(FireflyApp(dependencies: deps));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        150,
        maxScrolls: 100,
        scrollable: find
            .descendant(
              of: key('dashboard-scroll'),
              matching: find.byType(Scrollable),
            )
            .first,
      );
    }
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'empty state offers creation and returns without sending mutations',
    (tester) async {
      await start(tester);
      expect(
        find.text('Twój dziennik podróży jest jeszcze pusty.'),
        findsOneWidget,
      );
      await tap(tester, key('dashboard-empty-create'));
      expect(key('create-trip-page'), findsOneWidget);
      expect(key('create-trip-title'), findsOneWidget);
      await tap(tester, key('create-trip-cancel'));
      await tester.pumpAndSettle();
      expect(key('dashboard'), findsOneWidget);
      expect(backend.requests.every((r) => r.method == 'GET'), isTrue);
    },
  );
  testWidgets(
    'cards show data and preserve trip id in details and edit routes',
    (tester) async {
      body = tripsJson();
      await start(tester);
      await tap(tester, key('trip-${tripId(1)}'));
      expect(key('trip-details-page'), findsOneWidget);
      expect(
        tester.widget<TripDetailsPage>(find.byType(TripDetailsPage)).tripId,
        tripId(1),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('05–10.03.2026'), findsOneWidget);
      await tap(tester, key('trip-menu-${tripId(1)}'));
      await tap(tester, key('trip-menu-edit'));
      expect(find.text('Edycja podróży'), findsOneWidget);
      expect(
        tester
            .widget<TripDestinationPage>(find.byType(TripDestinationPage))
            .tripId,
        tripId(1),
      );
      expect(backend.requests.where((r) => r.method != 'GET'), isEmpty);
    },
  );
  testWidgets(
    'long press opens menu; cancel does not delete; confirm removes last trip',
    (tester) async {
      body = tripsJson();
      await start(tester);
      await tester.scrollUntilVisible(
        key('trip-${tripId(1)}'),
        150,
        scrollable: find
            .descendant(
              of: key('dashboard-scroll'),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.longPress(key('trip-${tripId(1)}'));
      await tester.pumpAndSettle();
      await tap(tester, key('trip-menu-delete'));
      await tap(tester, key('trip-delete-cancel'));
      expect(backend.requests.where((r) => r.method == 'DELETE'), isEmpty);
      await tap(tester, key('trip-menu-${tripId(1)}'));
      await tap(tester, key('trip-menu-delete'));
      await tap(tester, key('trip-delete-confirm'));
      expect(backend.requests.where((r) => r.method == 'DELETE'), hasLength(1));
      expect(find.text('Podróż została usunięta.'), findsWidgets);
      expect(
        find.text('Twój dziennik podróży jest jeszcze pusty.'),
        findsOneWidget,
      );
      expect(key('trip-${tripId(1)}'), findsNothing);
    },
  );
  testWidgets('API delete failure keeps the card and exposes error', (
    tester,
  ) async {
    body = tripsJson();
    rejectDelete = true;
    await start(tester);
    await tap(tester, key('trip-menu-${tripId(1)}'));
    await tap(tester, key('trip-menu-delete'));
    await tap(tester, key('trip-delete-confirm'));
    expect(find.text('Nie można usunąć podróży.'), findsWidgets);
    expect(key('trip-${tripId(1)}'), findsOneWidget);
  });
  testWidgets('initial error is distinct from empty state and retry recovers', (
    tester,
  ) async {
    rejectList = true;
    await start(tester);
    expect(key('dashboard-error'), findsOneWidget);
    expect(
      find.text('Twój dziennik podróży jest jeszcze pusty.'),
      findsNothing,
    );
    rejectList = false;
    await tap(tester, key('dashboard-retry'));
    expect(key('dashboard-empty-create'), findsOneWidget);
  });
  testWidgets('pull to refresh replaces collection', (tester) async {
    await start(tester);
    body = tripsJson();
    await tester.drag(key('dashboard-scroll'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(key('dashboard-create'), findsOneWidget);
    expect(backend.requests, hasLength(2));
  });
  testWidgets('future routes require a session', (tester) async {
    await tester.pumpWidget(FireflyApp(dependencies: deps));
    await tester.pumpAndSettle();
    final router = GoRouter.of(
      tester.element(find.byKey(const ValueKey('onboarding-pages'))),
    );
    for (final route in [
      AppRoutes.newTrip,
      AppRoutes.editTrip(tripId(1)),
      AppRoutes.tripDetails(tripId(1)),
    ]) {
      router.go(route);
      await tester.pumpAndSettle();
      expect(find.byType(TripDestinationPage), findsNothing);
      expect(find.byType(TripDetailsPage), findsNothing);
      expect(key('create-trip-page'), findsNothing);
      expect(find.byKey(const ValueKey('onboarding-pages')), findsOneWidget);
    }
  });
  testWidgets('load more appends next API page without losing first page', (
    tester,
  ) async {
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (request) async => AuthTestBackend.json(
        tripsJson(page: request.queryParameters['page'] as int, total: 21),
      ),
    );
    await start(tester);
    await tap(tester, key('dashboard-more'));
    await tap(tester, key('trip-menu-${tripId(21)}'));
    expect(key('trip-menu-edit'), findsOneWidget);
    expect(backend.requests.map((r) => r.queryParameters['page']), [1, 2]);
  });
  testWidgets(
    'empty state creation remains reachable with large text and keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester);
      await tap(tester, key('dashboard-empty-create'));
      expect(key('create-trip-page'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'large text and small screen keep creation and delete controls reachable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      body = tripsJson();
      await start(tester);
      await tap(tester, key('trip-menu-${tripId(1)}'));
      await tap(tester, key('trip-menu-delete'));
      await Scrollable.ensureVisible(
        tester.element(key('trip-delete-confirm')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      expect(key('trip-delete-confirm').hitTestable(), findsOneWidget);
      await tap(tester, key('trip-delete-cancel'));
      expect(tester.takeException(), isNull);
    },
  );
}
