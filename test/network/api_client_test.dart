import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/network/api_client.dart';
import 'package:firefly_mobile/core/network/jwt_interceptor.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_token_store.dart';

class TestAdapter implements HttpClientAdapter {
  TestAdapter(this.respond);

  final Future<ResponseBody> Function(RequestOptions) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => respond(options);

  @override
  void close({bool force = false}) {}
}

void main() {
  late SessionController session;
  late ApiClient client;
  late List<RequestOptions> sent;
  final tokens = SessionTokens(accessToken: 'access', refreshToken: 'refresh');

  setUp(() {
    session = SessionController(tokenStore: MemoryTokenStore());
    client = ApiClient(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: session,
    );
    sent = [];
    client.dio.httpClientAdapter = TestAdapter((options) async {
      sent.add(options);
      return ResponseBody.fromString(
        '{}',
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });
  });

  tearDown(() {
    client.dispose();
    session.dispose();
  });

  test(
    'uses the current access token and keeps refresh tokens out of headers',
    () async {
      await session.signIn(tokens);
      await client.dio.get('profile/me');
      expect(sent.single.uri.toString(), 'https://firefly.test/api/profile/me');
      expect(sent.single.headers['Authorization'], 'Bearer access');
      expect(sent.single.followRedirects, isFalse);
      await session.signIn(
        SessionTokens(accessToken: 'new-access', refreshToken: 'new-refresh'),
      );
      await client.dio.get('profile/me');
      expect(sent.last.headers['Authorization'], 'Bearer new-access');
    },
  );

  test('public requests never attach an existing token', () async {
    await session.signIn(tokens);
    await client.dio.post(
      'authentication/login',
      options: Options(extra: {JwtInterceptor.requiresAuth: false}),
    );
    expect(sent.single.headers.containsKey('Authorization'), isFalse);
  });

  test(
    'requests without a session do not use a stale authorization header',
    () async {
      await client.dio.get(
        'profile/me',
        options: Options(headers: {'authorization': 'stale'}),
      );
      expect(
        sent.single.headers.keys.any(
          (key) => key.toLowerCase() == 'authorization',
        ),
        isFalse,
      );
    },
  );

  test('blocks foreign destinations before contacting the adapter', () async {
    await session.signIn(tokens);
    for (final path in [
      'https://other.test/api/me',
      '/outside-api',
      '../admin',
    ]) {
      await expectLater(client.dio.get(path), throwsA(isA<DioException>()));
    }
    expect(sent, isEmpty);
    expect(session.isSignedIn, isTrue);
  });

  test('a 401 from a protected request clears the current session', () async {
    await session.signIn(tokens);
    client.dio.httpClientAdapter = TestAdapter(
      (options) async => ResponseBody.fromString('', 401),
    );
    await expectLater(
      client.dio.get('profile/me'),
      throwsA(isA<DioException>()),
    );
    expect(session.isSignedIn, isFalse);
  });

  test('a delayed 401 cannot clear a replacement session', () async {
    await session.signIn(tokens);
    final started = Completer<void>();
    final response = Completer<ResponseBody>();
    client.dio.httpClientAdapter = TestAdapter((options) {
      started.complete();
      return response.future;
    });
    final pending = expectLater(
      client.dio.get('profile/me'),
      throwsA(isA<DioException>()),
    );
    await started.future;
    await session.signIn(
      SessionTokens(accessToken: 'new', refreshToken: 'new-refresh'),
    );
    response.complete(ResponseBody.fromString('', 401));
    await pending;
    expect(session.accessToken, 'new');
  });

  test(
    'public 401 and other HTTP errors do not end the session or retry',
    () async {
      await session.signIn(tokens);
      var requests = 0;
      for (final status in [400, 401, 403, 429, 500]) {
        client.dio.httpClientAdapter = TestAdapter((options) async {
          requests++;
          return ResponseBody.fromString('', status);
        });
        await expectLater(
          client.dio.get(
            'profile/me',
            options: Options(
              extra: {JwtInterceptor.requiresAuth: status != 401},
            ),
          ),
          throwsA(isA<DioException>()),
        );
        expect(session.isSignedIn, isTrue);
      }
      expect(requests, 5);
    },
  );

  test('network failure leaves the session available', () async {
    await session.signIn(tokens);
    client.dio.httpClientAdapter = TestAdapter((options) async {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionTimeout,
      );
    });
    await expectLater(
      client.dio.get('profile/me'),
      throwsA(isA<DioException>()),
    );
    expect(session.isSignedIn, isTrue);
  });
}
