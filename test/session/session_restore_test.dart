import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/memory_token_store.dart';
import '../support/test_tokens.dart';

void main() {
  late MemoryTokenStore store;
  late AppDependencies dependencies;
  late AuthTestBackend backend;
  final renewed = testTokens(refresh: 'rotated-refresh');

  setUp(() {
    store = MemoryTokenStore();
    dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: store),
    );
    backend = AuthTestBackend(
      (_) async => AuthTestBackend.json(
        '{"token":"${renewed.accessToken}","refreshToken":"${renewed.refreshToken}"}',
      ),
    );
    dependencies.api.dio.httpClientAdapter = backend;
  });
  tearDown(() => dependencies.dispose());

  test(
    'empty storage finishes initialization without contacting API',
    () async {
      await dependencies.session.restore();
      expect(dependencies.session.isInitialized, isTrue);
      expect(dependencies.session.isSignedIn, isFalse);
      expect(backend.requests, isEmpty);
    },
  );

  test('restores a non-expired JWT once without refreshing', () async {
    store.tokens = testTokens();
    await Future.wait([
      dependencies.session.restore(),
      dependencies.session.restore(),
    ]);
    expect(dependencies.session.isSignedIn, isTrue);
    expect(store.reads, 1);
    expect(backend.requests, isEmpty);
  });

  test(
    'refreshes expired tokens and atomically saves the rotated pair',
    () async {
      store.tokens = testTokens(expired: true);
      await dependencies.session.restore();
      expect(
        backend.requests.single.uri.path,
        '/api/authentication/refresh-token',
      );
      expect(backend.requests.single.data, {'refreshToken': 'saved-refresh'});
      expect(
        backend.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(store.tokens?.refreshToken, 'rotated-refresh');
      expect(dependencies.session.accessToken, renewed.accessToken);
    },
  );

  test('invalid JWT cannot bypass refresh validation', () async {
    store.tokens = SessionTokens(
      accessToken: 'invalid',
      refreshToken: 'saved-refresh',
    );
    backend = AuthTestBackend(
      (_) async =>
          AuthTestBackend.json('{"token":"invalid","refreshToken":"rotated"}'),
    );
    dependencies.api.dio.httpClientAdapter = backend;
    await dependencies.session.restore();
    expect(dependencies.session.isSignedIn, isFalse);
    expect(store.tokens, isNull);
  });

  for (final status in [400, 401, 403]) {
    test('rejected refresh ($status) removes the saved session', () async {
      store.tokens = testTokens(expired: true);
      backend = AuthTestBackend(
        (_) async => AuthTestBackend.json('{}', status),
      );
      dependencies.api.dio.httpClientAdapter = backend;
      await dependencies.session.restore();
      expect(store.tokens, isNull);
      expect(dependencies.session.isSignedIn, isFalse);
      expect(dependencies.session.restorationError, isNull);
    });
  }

  for (final status in [429, 500]) {
    test(
      'temporary refresh failure ($status) keeps storage for retry',
      () async {
        final saved = testTokens(expired: true);
        store.tokens = saved;
        backend = AuthTestBackend(
          (_) async => AuthTestBackend.json('{}', status),
        );
        dependencies.api.dio.httpClientAdapter = backend;
        await dependencies.session.restore();
        expect(store.tokens, same(saved));
        expect(dependencies.session.isSignedIn, isFalse);
        expect(dependencies.session.restorationError, isNotNull);
        dependencies.api.dio.httpClientAdapter = AuthTestBackend(
          (_) async => AuthTestBackend.json(
            '{"token":"${renewed.accessToken}","refreshToken":"rotated"}',
          ),
        );
        await dependencies.session.retryRestore();
        expect(dependencies.session.isSignedIn, isTrue);
      },
    );
  }

  test('logout during refresh cannot resurrect a session', () async {
    store.tokens = testTokens(expired: true);
    final response = Completer<ResponseBody>();
    final started = Completer<void>();
    dependencies.api.dio.httpClientAdapter = AuthTestBackend((_) {
      started.complete();
      return response.future;
    });
    final restoring = dependencies.session.restore();
    await started.future;
    await dependencies.session.signOut();
    response.complete(
      AuthTestBackend.json(
        '{"token":"${renewed.accessToken}","refreshToken":"rotated"}',
      ),
    );
    await restoring;
    expect(store.tokens, isNull);
    expect(dependencies.session.isSignedIn, isFalse);
  });

  test('storage failure does not expose a restored session', () async {
    store.tokens = testTokens(expired: true);
    store.failWrites = true;
    await dependencies.session.restore();
    expect(dependencies.session.isSignedIn, isFalse);
    expect(store.tokens, isNull);
  });

  test(
    'refresh response never replays an old request under a new login',
    () async {
      final old = testTokens(refresh: 'old-refresh');
      final replacement = testTokens(refresh: 'replacement-refresh');
      await dependencies.session.signIn(old);
      final response = Completer<ResponseBody>();
      final started = Completer<void>();
      var protectedRequests = 0;
      dependencies.api.dio.httpClientAdapter = AuthTestBackend((request) async {
        if (request.uri.path.endsWith('/refresh-token')) {
          started.complete();
          return response.future;
        }
        protectedRequests++;
        return AuthTestBackend.json('{}', 401);
      });
      final pending = expectLater(
        dependencies.api.dio.get('profile/me'),
        throwsA(isA<DioException>()),
      );
      await started.future;
      await dependencies.session.signIn(replacement);
      response.complete(
        AuthTestBackend.json(
          '{"token":"${renewed.accessToken}","refreshToken":"old-rotated"}',
        ),
      );
      await pending;
      expect(store.tokens, same(replacement));
      expect(protectedRequests, 1);
    },
  );

  test(
    'a second protected 401 stops after one retry and clears the session',
    () async {
      await dependencies.session.signIn(testTokens());
      var protectedRequests = 0;
      var refreshes = 0;
      dependencies.api.dio.httpClientAdapter = AuthTestBackend((request) async {
        if (request.uri.path.endsWith('/refresh-token')) {
          refreshes++;
          return AuthTestBackend.json(
            '{"token":"${renewed.accessToken}","refreshToken":"rotated"}',
          );
        }
        protectedRequests++;
        return AuthTestBackend.json('{}', 401);
      });
      await expectLater(
        dependencies.api.dio.get('profile/me'),
        throwsA(isA<DioException>()),
      );
      expect(refreshes, 1);
      expect(protectedRequests, 2);
      expect(dependencies.session.isSignedIn, isFalse);
      expect(store.tokens, isNull);
    },
  );

  test('concurrent 401s share one refresh and retry with the rotated JWT', () async {
    await dependencies.session.signIn(testTokens());
    final response = Completer<ResponseBody>();
    var refreshes = 0;
    var rejected = 0;
    dependencies.api.dio.httpClientAdapter = AuthTestBackend((request) async {
      if (request.uri.path.endsWith('/refresh-token')) {
        refreshes++;
        return response.future;
      }
      if (request.headers['Authorization'] == 'Bearer ${renewed.accessToken}') {
        return AuthTestBackend.json('{}');
      }
      rejected++;
      if (rejected == 2) {
        scheduleMicrotask(
          () => response.complete(
            AuthTestBackend.json(
              '{"token":"${renewed.accessToken}","refreshToken":"rotated-refresh"}',
            ),
          ),
        );
      }
      return AuthTestBackend.json('{}', 401);
    });
    await Future.wait([
      dependencies.api.dio.get('profile/me'),
      dependencies.api.dio.get('profile/me'),
    ]);
    expect(refreshes, 1);
    expect(store.tokens?.refreshToken, 'rotated-refresh');
  });
}
