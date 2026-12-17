import '../test/support/dashboard_test_data.dart';

import 'dart:async';

import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:firefly_mobile/core/storage/secure_token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../test/support/auth_test_backend.dart';
import '../test/support/test_tokens.dart';

class _DelayedSecureTokenStore extends SecureTokenStore {
  final ready = Completer<void>();

  @override
  Future<SessionTokens?> read() async {
    await ready.future;
    return super.read();
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('splash, all onboarding slides and restored platform session', (
    tester,
  ) async {
    final store = _DelayedSecureTokenStore();
    await store.clear();
    var dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: store),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      dependencies.dispose();
      await store.clear();
    });
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    await binding.convertFlutterSurfaceToImage();
    await tester.pumpAndSettle();
    await binding.takeScreenshot('splash');
    store.ready.complete();
    await dependencies.session.restore();
    await tester.pumpAndSettle();
    expect(find.text('Jedna podróż,\njeden świetlik'), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();
    final pages = find.byKey(const ValueKey('onboarding-pages'));
    for (var index = 0; index < 3; index++) {
      await tester.pump(const Duration(seconds: 1));
      await binding.takeScreenshot('onboarding-${index + 1}');
      if (index < 2) {
        await tester.drag(pages, const Offset(-400, 0));
        await tester.pumpAndSettle();
      }
    }
    final register = find.byKey(const ValueKey('onboarding-register'));
    await tester.ensureVisible(register);
    await tester.tap(register);
    await tester.pumpAndSettle();
    expect(find.text('REJESTRACJA'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final login = find.byKey(const ValueKey('onboarding-login'));
    await tester.ensureVisible(login);
    await tester.tap(login);
    await tester.pumpAndSettle();
    expect(find.text('LOGOWANIE'), findsOneWidget);

    await store.write(testTokens(expired: true));
    await tester.pumpWidget(const SizedBox.shrink());
    dependencies.dispose();
    dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: SecureTokenStore()),
    );
    final rotated = testTokens(refresh: 'rotated-platform-refresh');
    final backend = AuthTestBackend((request) async {
      if (request.uri.path.endsWith('/trips')) {
        return AuthTestBackend.json(emptyTripsJson);
      }
      expect(request.uri.path, '/api/authentication/refresh-token');
      expect(request.data, {'refreshToken': 'saved-refresh'});
      expect(request.headers.containsKey('Authorization'), isFalse);
      return AuthTestBackend.json(
        '{"token":"${rotated.accessToken}","refreshToken":"${rotated.refreshToken}"}',
      );
    });
    dependencies.api.dio.httpClientAdapter = backend;
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await dependencies.session.restore();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dashboard')), findsOneWidget);
    expect(
      (await SecureTokenStore().read())?.refreshToken,
      'rotated-platform-refresh',
    );
    expect(
      backend.requests.where((r) => r.uri.path.contains('/authentication/')),
      hasLength(1),
    );
    await dependencies.session.signOut();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('onboarding-pages')), findsOneWidget);
    expect(await store.read(), isNull);
    expect(tester.takeException(), isNull);
  });
}
