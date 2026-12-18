import '../test/support/dashboard_test_data.dart';

import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/storage/secure_token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/auth_test_backend.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Pixel 8 authentication, navigation and platform secure storage',
    (tester) async {
      final store = SecureTokenStore();
      await store.clear();
      final session = SessionController(tokenStore: store);
      final dependencies = AppDependencies(
        config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
        session: session,
      );
      final backend = AuthTestBackend((request) async {
        if (request.uri.path.endsWith('/trips')) {
          return AuthTestBackend.json(emptyTripsJson);
        }
        if (request.uri.path == '/api/profile/me') {
          expect(request.headers['Authorization'], 'Bearer integration-access');
          return AuthTestBackend.json(
            '{"id":"test","userName":"traveler","email":"integration@example.com","avatarUrl":null,"isPublic":true,"hasPassword":true}',
          );
        }
        expect(request.headers.containsKey('Authorization'), isFalse);
        expect(request.data['password'], 'Password1!');
        if (request.uri.path.endsWith('/register')) {
          expect(request.data['email'], 'integration@example.com');
          expect(request.data['username'], 'traveler');
          return AuthTestBackend.json('');
        }
        expect(request.uri.path, '/api/authentication/login');
        expect(request.data['identifier'], 'integration@example.com');
        return AuthTestBackend.json(
          '{"token":"integration-access","refreshToken":"integration-refresh"}',
        );
      });
      dependencies.api.dio.httpClientAdapter = backend;
      addTearDown(() async {
        await session.signOut();
        await tester.pumpWidget(const SizedBox.shrink());
        dependencies.dispose();
      });

      await tester.pumpWidget(FireflyApp(dependencies: dependencies));
      await session.restore();
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('onboarding-login')),
      );
      await tester.tap(find.byKey(const ValueKey('onboarding-login')));
      await tester.pumpAndSettle();
      expect(find.text('LOGOWANIE'), findsOneWidget);
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
      await binding.takeScreenshot('auth-login');
      await tester.tap(find.byKey(const ValueKey('register-tab')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('auth-username')), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await binding.takeScreenshot('auth-register');
      await tester.enterText(
        find.byKey(const ValueKey('auth-email')),
        'integration@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-username')),
        'traveler',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'Password1!',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-confirmation')),
        'Password1!',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('registration-success')),
        findsOneWidget,
      );
      expect(await store.read(), isNull);
      final login = find.text('Przejdź do logowania');
      await tester.ensureVisible(login);
      await tester.tap(login);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('auth-email')),
        'integration@example.com',
      );
      await tester.enterText(
        find.byKey(const ValueKey('auth-password')),
        'Password1!',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(
        backend.requests.where((r) => r.uri.path.contains('/authentication/')),
        hasLength(2),
      );
      final persisted = await SecureTokenStore().read();
      expect(persisted?.accessToken, 'integration-access');
      expect(persisted?.refreshToken, 'integration-refresh');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dashboard')), findsOneWidget);
      await binding.takeScreenshot('home');

      for (final destination in [
        ('map', 'Mapa podróży'),
        ('community', 'Społeczność Firefly'),
        ('statistics', 'Twoje statystyki'),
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
      await tester.tap(find.byKey(const ValueKey('open-profile')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('profile-email')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Twoje statystyki'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dashboard')), findsOneWidget);
      await session.signOut();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('onboarding-pages')), findsOneWidget);
      expect(await store.read(), isNull);
      expect(tester.takeException(), isNull);
    },
  );
}
