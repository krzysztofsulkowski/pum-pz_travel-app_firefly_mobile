import '../support/dashboard_test_data.dart';

import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/router/app_routes.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:firefly_mobile/shared/widgets/firefly_bottom_navigation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/memory_token_store.dart';
import '../support/auth_test_backend.dart';
import '../support/profile_test_data.dart';

void main() {
  late AppDependencies dependencies;

  setUp(() {
    dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
      profileImagePicker: TestProfileImagePicker(),
    );
    dependencies.api.dio.httpClientAdapter = AuthTestBackend(
      (request) async => AuthTestBackend.json(
        request.uri.path.endsWith('/trips') ? emptyTripsJson : profileJson,
      ),
    );
  });
  tearDown(() => dependencies.dispose());

  Future<void> start(WidgetTester tester, {bool signedIn = false}) async {
    if (signedIn) {
      await dependencies.session.signIn(
        SessionTokens(accessToken: 'test-access', refreshToken: 'test-refresh'),
      );
    }
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await tester.pumpAndSettle();
  }

  testWidgets('keeps auth routes separate from the main shell', (tester) async {
    await start(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('onboarding-login')));
    await tester.tap(find.byKey(const ValueKey('onboarding-login')));
    await tester.pumpAndSettle();
    expect(find.text('LOGOWANIE'), findsOneWidget);
    expect(find.byType(FireflyBottomNavigation), findsNothing);
    await tester.tap(find.byKey(const ValueKey('register-tab')));
    await tester.pumpAndSettle();
    expect(find.text('REJESTRACJA'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('login-tab')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nie pamiętam hasła'));
    await tester.pumpAndSettle();
    expect(find.text('ZMIANA HASŁA'), findsOneWidget);
  });

  testWidgets('protects the main routes and reacts to session changes', (
    tester,
  ) async {
    await start(tester);
    final router = GoRouter.of(
      tester.element(find.byKey(const ValueKey('onboarding-pages'))),
    );
    router.go(AppRoutes.statistics);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-pages')), findsOneWidget);
    await dependencies.session.signIn(
      SessionTokens(accessToken: 'test', refreshToken: 'refresh'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard')), findsOneWidget);
    await dependencies.session.signOut();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-pages')), findsOneWidget);
    expect(find.byType(FireflyBottomNavigation), findsNothing);
  });

  testWidgets('switches tabs in Figma order and returns from profile', (
    tester,
  ) async {
    await start(tester, signedIn: true);
    for (final destination in [
      ('map', 'Mapa podróży'),
      ('community', 'Społeczność Firefly'),
      ('statistics', 'Twoje statystyki'),
      ('home', 'TWOJA KOLEKCJA\nŚWIETLIKÓW:'),
    ]) {
      await tester.tap(find.byKey(ValueKey('tab-${destination.$1}')));
      await tester.pumpAndSettle();
      expect(
        destination.$1 == 'map'
            ? find.byKey(const ValueKey('global-map-page'))
            : find.text(destination.$2),
        findsOneWidget,
      );
    }
    await tester.tap(find.byKey(const ValueKey('tab-home')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-profile')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-email')), findsOneWidget);
    expect(find.byType(FireflyBottomNavigation), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-map')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('global-map-page')), findsOneWidget);
    expect(
      tester
          .widget<FireflyBottomNavigation>(find.byType(FireflyBottomNavigation))
          .currentIndex,
      1,
    );
  });

  testWidgets('shows a recoverable unknown route', (tester) async {
    await start(tester, signedIn: true);
    GoRouter.of(tester.element(find.byKey(const ValueKey('dashboard'))))
        .go('/missing');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nie znaleziono ekranu. Wróć do aplikacji'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard')), findsOneWidget);
  });

  testWidgets('fits a small screen with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await start(tester, signedIn: true);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('open-profile')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
