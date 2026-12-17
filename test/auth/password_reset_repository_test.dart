import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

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
    backend = AuthTestBackend((_) async => AuthTestBackend.json(''));
    dependencies.api.dio.httpClientAdapter = backend;
  });
  tearDown(() => dependencies.dispose());

  test('forgot password sends only email and accepts empty success', () async {
    await dependencies.auth.forgotPassword(email: ' user@example.com ');
    expect(
      backend.requests.single.uri.path,
      '/api/authentication/forgot-password',
    );
    expect(backend.requests.single.data, {'email': 'user@example.com'});
    expect(
      backend.requests.single.headers.containsKey('Authorization'),
      isFalse,
    );
    expect(store.tokens, isNull);
  });

  test(
    'reset preserves raw token and password, omits username and clears session',
    () async {
      await dependencies.session.signIn(
        SessionTokens(accessToken: 'access', refreshToken: 'refresh'),
      );
      final result = await dependencies.auth.resetPassword(
        email: ' user@example.com ',
        token: 'CfDJ+raw/token==',
        newPassword: ' NewPassword1! ',
      );
      expect(result, PasswordResetResult.success);
      expect(
        backend.requests.single.uri.path,
        '/api/authentication/reset-password',
      );
      expect(backend.requests.single.data, {
        'email': 'user@example.com',
        'token': 'CfDJ+raw/token==',
        'newPassword': ' NewPassword1! ',
      });
      expect(
        backend.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(dependencies.session.isSignedIn, isFalse);
      expect(store.tokens, isNull);
    },
  );

  test(
    'storage failure after successful reset is reported as completed',
    () async {
      await dependencies.session.signIn(
        SessionTokens(accessToken: 'access', refreshToken: 'refresh'),
      );
      store.failClears = true;
      final result = await dependencies.auth.resetPassword(
        email: 'user@example.com',
        token: 'token',
        newPassword: 'Password1!',
      );
      expect(result, PasswordResetResult.sessionStorageUnavailable);
      expect(dependencies.session.isSignedIn, isFalse);
    },
  );

  for (final status in [400, 401, 403, 429, 500]) {
    test(
      'reset HTTP $status reports API error without clearing the current session',
      () async {
        await dependencies.session.signIn(
          SessionTokens(accessToken: 'access', refreshToken: 'refresh'),
        );
        dependencies.api.dio.httpClientAdapter = AuthTestBackend(
          (_) async => AuthTestBackend.json(
            '{"detail":"Token wygasł lub został wykorzystany."}',
            status,
          ),
        );
        await expectLater(
          dependencies.auth.resetPassword(
            email: 'user@example.com',
            token: 'token',
            newPassword: 'Password1!',
          ),
          throwsA(isA<AuthFailure>()),
        );
        expect(dependencies.session.isSignedIn, isTrue);
        expect(store.tokens, isNotNull);
      },
    );
  }

  test('network failure is retryable and does not create a session', () async {
    dependencies.api.dio.httpClientAdapter = AuthTestBackend(
      (request) async => throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionTimeout,
      ),
    );
    await expectLater(
      dependencies.auth.forgotPassword(email: 'user@example.com'),
      throwsA(
        isA<AuthFailure>().having(
          (e) => e.message,
          'message',
          contains('Sprawdź połączenie'),
        ),
      ),
    );
    expect(store.tokens, isNull);
  });
}
