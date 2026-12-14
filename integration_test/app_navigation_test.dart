import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:firefly_mobile/core/storage/secure_token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Pixel 8 navigation and platform secure storage', (tester) async {
    final store = SecureTokenStore();
    await store.clear();
    final session = SessionController(tokenStore: store);
    final dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: session,
    );
    addTearDown(() async {
      await session.signOut();
      await tester.pumpWidget(const SizedBox.shrink());
      dependencies.dispose();
    });

    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    expect(find.text('LOGOWANIE'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('register-tab')));
    await tester.pumpAndSettle();
    expect(find.text('REJESTRACJA'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('login-tab')));
    await tester.pumpAndSettle();

    await session.signIn(
      SessionTokens(
        accessToken: 'integration-access',
        refreshToken: 'integration-refresh',
      ),
    );
    final persisted = await SecureTokenStore().read();
    expect(persisted?.accessToken, 'integration-access');
    expect(persisted?.refreshToken, 'integration-refresh');
    await tester.pumpAndSettle();
    expect(find.text('Twój dziennik podróży'), findsOneWidget);
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('home');

    for (final destination in [
      ('map', 'Mapa podróży'),
      ('community', 'Społeczność Firefly'),
      ('statistics', 'Twoje statystyki'),
    ]) {
      await tester.tap(find.byKey(ValueKey('tab-${destination.$1}')));
      await tester.pumpAndSettle();
      expect(find.text(destination.$2), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('open-profile')));
    await tester.pumpAndSettle();
    expect(find.text('Twój profil'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Twoje statystyki'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Twój dziennik podróży'), findsOneWidget);
    await session.signOut();
    await tester.pumpAndSettle();
    expect(find.text('LOGOWANIE'), findsOneWidget);
    expect(await store.read(), isNull);
    expect(tester.takeException(), isNull);
  });
}
