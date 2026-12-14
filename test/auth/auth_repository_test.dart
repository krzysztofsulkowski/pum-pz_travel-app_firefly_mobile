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

  setUp(() {
    store = MemoryTokenStore();
    dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: store),
    );
  });
  tearDown(() => dependencies.dispose());

  test(
    'network failure shows a retry message without creating a session',
    () async {
      dependencies.api.dio.httpClientAdapter = AuthTestBackend((request) async {
        throw DioException(
          requestOptions: request,
          type: DioExceptionType.connectionTimeout,
        );
      });
      await expectLater(
        dependencies.auth.login(
          email: 'user@example.com',
          password: 'password',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (e) => e.message,
            'message',
            contains('Sprawdź połączenie'),
          ),
        ),
      );
      expect(store.tokens, isNull);
      expect(dependencies.session.isSignedIn, isFalse);
    },
  );

  test(
    'login uses backend contract and persists tokens before signing in',
    () async {
      final backend = AuthTestBackend(
        (_) async =>
            AuthTestBackend.json('{"token":"access","refreshToken":"refresh"}'),
      );
      dependencies.api.dio.httpClientAdapter = backend;
      await dependencies.auth.login(
        email: ' user@example.com ',
        password: ' secret ',
      );
      expect(backend.requests.single.uri.path, '/api/authentication/login');
      expect(backend.requests.single.data, {
        'identifier': 'user@example.com',
        'password': ' secret ',
      });
      expect(
        backend.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(store.tokens?.accessToken, 'access');
      expect(store.tokens?.refreshToken, 'refresh');
      expect(dependencies.session.isSignedIn, isTrue);
    },
  );

  test(
    'registration accepts empty success, sends no JWT and creates no session',
    () async {
      await dependencies.session.signIn(
        SessionTokens(accessToken: 'old', refreshToken: 'old-refresh'),
      );
      final backend = AuthTestBackend((_) async => AuthTestBackend.json(''));
      dependencies.api.dio.httpClientAdapter = backend;
      await dependencies.auth.register(
        email: ' user@example.com ',
        username: ' traveler ',
        password: 'Password1!',
      );
      expect(backend.requests.single.uri.path, '/api/authentication/register');
      expect(backend.requests.single.data, {
        'email': 'user@example.com',
        'username': 'traveler',
        'password': 'Password1!',
      });
      expect(
        backend.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(store.tokens?.accessToken, 'old');
    },
  );

  test(
    'invalid login response and storage failure never open the session',
    () async {
      dependencies.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async => AuthTestBackend.json('{"token":"private"}'),
      );
      await expectLater(
        dependencies.auth.login(
          email: 'user@example.com',
          password: 'password',
        ),
        throwsA(isA<AuthFailure>()),
      );
      expect(store.tokens, isNull);
      store.failWrites = true;
      dependencies.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async =>
            AuthTestBackend.json('{"token":"access","refreshToken":"refresh"}'),
      );
      await expectLater(
        dependencies.auth.login(
          email: 'user@example.com',
          password: 'password',
        ),
        throwsA(isA<AuthFailure>()),
      );
      expect(dependencies.session.isSignedIn, isFalse);
    },
  );

  test(
    'handles ProblemDetails, validation, throttling and server errors',
    () async {
      for (final scenario in [
        (
          400,
          '{"detail":"Nieprawidłowy login lub hasło."}',
          'Nieprawidłowy login lub hasło.',
        ),
        (
          400,
          '{"errors":{"Email":["Niepoprawny e-mail"]}}',
          'Niepoprawny e-mail',
        ),
        (
          400,
          '{"detail":"Sprawdź swoją skrzynkę e-mail."}',
          'Sprawdź swoją skrzynkę e-mail.',
        ),
        (429, '', 'Zbyt wiele prób.'),
        (
          500,
          '{"detail":"internal private exception"}',
          'Serwer jest chwilowo niedostępny.',
        ),
      ]) {
        dependencies.api.dio.httpClientAdapter = AuthTestBackend(
          (_) async => AuthTestBackend.json(scenario.$2, scenario.$1),
        );
        await expectLater(
          dependencies.auth.login(
            email: 'user@example.com',
            password: 'password',
          ),
          throwsA(
            isA<AuthFailure>().having(
              (e) => e.message,
              'message',
              contains(scenario.$3),
            ),
          ),
        );
        expect(dependencies.session.isSignedIn, isFalse);
      }
    },
  );
}
