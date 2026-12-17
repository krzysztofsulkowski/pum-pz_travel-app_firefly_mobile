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

void main() {
  late AppDependencies deps;
  late AuthTestBackend backend;
  setUp(() {
    deps = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async => AuthTestBackend.json('{}', 201),
    );
  });
  tearDown(() => deps.dispose());
  Finder key(String value) => find.byKey(ValueKey(value));
  TripDraft readyDraft() => TripDraft(
    title: 'Weekend',
    startDate: DateTime(2026, 3, 10),
    endDate: DateTime(2026, 3, 10),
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
  testWidgets('API error preserves input and permits an explicit retry', (
    tester,
  ) async {
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async =>
          AuthTestBackend.json('{"detail":"Nie zapisano podróży."}', 400),
    );
    await start(tester, draft: readyDraft());
    await enter(tester, 'create-trip-description', 'Moje notatki');
    await tap(tester, key('create-trip-save'));
    expect(find.text('Nie zapisano podróży.'), findsOneWidget);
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
    deps.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json('{}', 201),
    );
    await tap(tester, key('create-trip-save'));
    expect(find.text('Lista podróży'), findsOneWidget);
  });
  testWidgets('pending save locks input, calendar, cancel and system back', (
    tester,
  ) async {
    final response = Completer<ResponseBody>();
    deps.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) => response.future,
    );
    await start(tester, draft: readyDraft());
    await tester.tap(key('create-trip-save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(backend.requests, hasLength(1));
    expect(
      tester.widget<TextFormField>(key('create-trip-title')).enabled,
      isFalse,
    );
    expect(
      tester.widget<TextButton>(key('create-trip-cancel')).onPressed,
      isNull,
    );
    expect(
      tester.widget<IconButton>(key('create-trip-calendar')).onPressed,
      isNull,
    );
    await tester.tap(key('create-trip-save'));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(key('create-trip-page'), findsOneWidget);
    expect(backend.requests, hasLength(1));
    response.complete(AuthTestBackend.json('{}', 201));
    await tester.pumpAndSettle();
    expect(find.text('Lista podróży'), findsOneWidget);
  });
  testWidgets('cancel from direct route returns to Dashboard without POST', (
    tester,
  ) async {
    await start(tester, draft: readyDraft());
    await tap(tester, key('create-trip-cancel'));
    expect(find.text('Lista podróży'), findsOneWidget);
    expect(backend.requests, isEmpty);
  });
  testWidgets(
    'successful creation pops to Dashboard and reloads real returned list',
    (tester) async {
      var saved = false;
      deps.api.dio.httpClientAdapter = backend = AuthTestBackend((
        request,
      ) async {
        if (request.method == 'POST') {
          saved = true;
          return AuthTestBackend.json(jsonEncode(tripJson(1)), 201);
        }
        return AuthTestBackend.json(saved ? tripsJson() : emptyTripsJson);
      });
      await start(tester, fullApp: true);
      await tap(tester, key('dashboard-empty-create'));
      await enter(tester, 'create-trip-title', 'Podróż 1');
      await chooseDay(tester);
      await tap(tester, key('create-trip-save'));
      expect(key('dashboard'), findsOneWidget);
      expect(key('create-trip-page'), findsNothing);
      expect(backend.requests.map((r) => r.method), ['GET', 'POST', 'GET']);
      final body = backend.requests[1].data as Map<String, dynamic>;
      expect(body['stops'], isEmpty);
      expect(body['startDate'], '2026-03-10T00:00:00.000Z');
      expect(body['endDate'], body['startDate']);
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
      expect(find.text('Podróż 1'), findsOneWidget);
    },
  );
  testWidgets('small screen, keyboard and double text keep the form usable', (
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
    await enter(tester, 'create-trip-description', 'Notatka\nz podróży');
    expect(key('create-trip-save').hitTestable(), findsOneWidget);
    await tap(tester, key('create-trip-save'));
    expect(find.text('Lista podróży'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
