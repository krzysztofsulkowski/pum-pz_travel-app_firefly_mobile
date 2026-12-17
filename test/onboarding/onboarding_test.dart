import '../support/auth_test_backend.dart';
import '../support/dashboard_test_data.dart';

import 'dart:async';

import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:firefly_mobile/features/onboarding/presentation/splash_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';

class DelayedTokenStore extends MemoryTokenStore {
  final ready = Completer<SessionTokens?>();

  @override
  Future<SessionTokens?> read() => ready.future;
}

void main() {
  late MemoryTokenStore store;
  late AppDependencies dependencies;

  Future<void> start(WidgetTester tester, {MemoryTokenStore? storage}) async {
    store = storage ?? MemoryTokenStore();
    dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: store),
    );
    dependencies.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json(emptyTripsJson),
    );
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('keeps splash visible until secure storage finishes', (
    tester,
  ) async {
    final delayed = DelayedTokenStore();
    await start(tester, storage: delayed);
    await tester.pump();
    expect(find.byType(SplashPage), findsOneWidget);
    expect(find.text('ładowanie...'), findsOneWidget);
    delayed.ready.complete(null);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-pages')), findsOneWidget);
    expect(find.byType(SplashPage), findsNothing);
  });

  testWidgets('saved valid session opens Dashboard without onboarding', (
    tester,
  ) async {
    final saved = MemoryTokenStore()..tokens = testTokens();
    await start(tester, storage: saved);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard')), findsOneWidget);
    expect(find.byKey(const ValueKey('onboarding-pages')), findsNothing);
  });

  testWidgets('swipes both ways and next opens the last slide', (tester) async {
    await start(tester);
    await tester.pumpAndSettle();
    final pages = find.byKey(const ValueKey('onboarding-pages'));
    await tester.drag(pages, const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Zapisz trasę punkt\npo punkcie'), findsOneWidget);
    await tester.drag(pages, const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Jedna podróż,\njeden świetlik'), findsOneWidget);
    await tapVisible(tester, find.text('DALEJ').last);
    await tapVisible(tester, find.text('DALEJ').last);
    expect(find.text('Zobacz, jak daleko\ndotarłeś'), findsOneWidget);
    await tapVisible(tester, find.text('ROZPOCZNIJ'));
    expect(find.text('LOGOWANIE'), findsOneWidget);
  });

  testWidgets('skip, login and register reuse the existing auth routes', (
    tester,
  ) async {
    await start(tester);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('POMIŃ'));
    expect(find.text('LOGOWANIE'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const ValueKey('onboarding-register')));
    expect(find.text('REJESTRACJA'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const ValueKey('onboarding-login')));
    expect(find.text('LOGOWANIE'), findsOneWidget);
  });

  testWidgets('storage error offers retry and continuing without a session', (
    tester,
  ) async {
    final delayed = DelayedTokenStore();
    await start(tester, storage: delayed);
    delayed.ready.completeError(StateError('Storage unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('Spróbuj ponownie'), findsOneWidget);
    await tapVisible(tester, find.text('Przejdź dalej'));
    expect(find.byKey(const ValueKey('onboarding-pages')), findsOneWidget);
    expect(dependencies.session.isSignedIn, isFalse);
  });

  testWidgets('all slides remain scrollable at 320px and double text size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester);
    await tester.pumpAndSettle();
    for (var index = 0; index < 3; index++) {
      expect(tester.takeException(), isNull);
      final login = find.byKey(const ValueKey('onboarding-login'));
      await tester.ensureVisible(login);
      expect(login.hitTestable(), findsOneWidget);
      if (index < 2) await tapVisible(tester, find.text('DALEJ').last);
    }
    await tapVisible(tester, find.byKey(const ValueKey('onboarding-register')));
    expect(find.text('REJESTRACJA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
