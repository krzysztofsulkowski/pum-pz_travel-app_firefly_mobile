import '../support/dashboard_test_data.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/auth_test_backend.dart';
import '../support/memory_token_store.dart';

void main() {
  late MemoryTokenStore store;
  late AppDependencies dependencies;
  late AuthTestBackend backend;

  setUp(() {
    store = MemoryTokenStore();
    dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: store),
    );
    backend = AuthTestBackend(
      (request) async => AuthTestBackend.json(
        request.uri.path.endsWith('/trips')
            ? emptyTripsJson
            : '{"token":"access","refreshToken":"refresh"}',
      ),
    );
    dependencies.api.dio.httpClientAdapter = backend;
  });
  tearDown(() => dependencies.dispose());

  Finder field(String name) => find.byKey(ValueKey('auth-$name'));

  Future<void> start(WidgetTester tester, {bool register = false}) async {
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    final login = find.byKey(const ValueKey('onboarding-login'));
    await tester.ensureVisible(login);
    await tester.tap(login);
    await tester.pumpAndSettle();
    if (register) {
      await tester.ensureVisible(find.byKey(const ValueKey('register-tab')));
      await tester.tap(find.byKey(const ValueKey('register-tab')));
      await tester.pumpAndSettle();
    }
  }

  Future<void> submit(WidgetTester tester) async {
    final button = find.byKey(const ValueKey('auth-submit'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
  }

  Future<void> fill(WidgetTester tester, {bool register = false}) async {
    await tester.enterText(field('email'), 'user@example.com');
    if (register) await tester.enterText(field('username'), 'traveler');
    await tester.enterText(field('password'), 'Password1!');
    if (register) await tester.enterText(field('confirmation'), 'Password1!');
  }

  testWidgets('rejects invalid email and empty password without calling API', (
    tester,
  ) async {
    await start(tester);
    await tester.enterText(field('email'), 'invalid');
    await submit(tester);
    await tester.pumpAndSettle();
    expect(find.text('Podaj poprawny adres e-mail.'), findsOneWidget);
    expect(find.text('Podaj hasło.'), findsOneWidget);
    expect(backend.requests, isEmpty);
  });

  testWidgets('successful login saves session and opens home', (tester) async {
    await start(tester);
    await fill(tester);
    await submit(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard')), findsOneWidget);
    expect(store.tokens?.accessToken, 'access');
    expect(store.tokens?.refreshToken, 'refresh');
  });

  testWidgets('disables repeated submission and navigation during loading', (
    tester,
  ) async {
    final response = Completer<ResponseBody>();
    backend = AuthTestBackend((_) => response.future);
    dependencies.api.dio.httpClientAdapter = backend;
    await start(tester);
    await fill(tester);
    await submit(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('auth-submit')))
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('register-tab')))
          .onPressed,
      isNull,
    );
    expect(backend.requests, hasLength(1));
    response.complete(
      AuthTestBackend.json('{"detail":"Nieprawidłowy login lub hasło."}', 400),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nieprawidłowy login lub hasło.'), findsOneWidget);
    expect(dependencies.session.isSignedIn, isFalse);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('auth-submit')))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('registration validates password policy and matching passwords', (
    tester,
  ) async {
    await start(tester, register: true);
    await fill(tester, register: true);
    await tester.enterText(field('username'), 'ab');
    await tester.enterText(field('password'), 'short');
    await submit(tester);
    await tester.pumpAndSettle();
    expect(backend.requests, isEmpty);
    expect(find.text('Hasła muszą być identyczne.'), findsOneWidget);
    expect(find.textContaining('Hasło: minimum 8'), findsOneWidget);
    expect(find.textContaining('od 3 do 50'), findsOneWidget);
  });

  testWidgets(
    'registration shows success without logging in and returns to login',
    (tester) async {
      backend = AuthTestBackend((_) async => AuthTestBackend.json(''));
      dependencies.api.dio.httpClientAdapter = backend;
      await start(tester, register: true);
      await fill(tester, register: true);
      await submit(tester);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('registration-success')),
        findsOneWidget,
      );
      expect(dependencies.session.isSignedIn, isFalse);
      expect(store.tokens, isNull);
      expect(field('password'), findsNothing);
      final login = find.text('Przejdź do logowania');
      await tester.ensureVisible(login);
      await tester.tap(login);
      await tester.pumpAndSettle();
      expect(field('email'), findsOneWidget);
      expect(find.text('ZALOGUJ SIĘ'), findsOneWidget);
    },
  );

  testWidgets(
    'storage failure keeps login visible and displays recovery message',
    (tester) async {
      store.failWrites = true;
      await start(tester);
      await fill(tester);
      await submit(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('bezpiecznie zapisać sesji'), findsOneWidget);
      expect(dependencies.session.isSignedIn, isFalse);
    },
  );

  testWidgets(
    'forms remain usable on small screens with keyboard and enlarged text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await start(tester, register: true);
      await fill(tester, register: true);
      await submit(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('registration-success')),
        findsOneWidget,
      );
    },
  );
}
