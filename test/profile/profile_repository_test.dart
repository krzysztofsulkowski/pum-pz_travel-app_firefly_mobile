import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/features/auth/data/auth_repository.dart';
import 'package:firefly_mobile/features/profile/data/profile_image.dart';
import 'package:firefly_mobile/features/profile/data/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/auth_test_backend.dart';
import '../support/memory_token_store.dart';
import '../support/profile_test_data.dart';
import '../support/test_tokens.dart';

void main() {
  late MemoryTokenStore store;
  late AppDependencies dependencies;
  late AuthTestBackend backend;
  final profile = UserProfile.fromJson(jsonDecode(profileJson));
  setUp(() async {
    store = MemoryTokenStore();
    dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://firefly.test/api/'),
      session: SessionController(tokenStore: store),
    );
    await dependencies.session.signIn(testTokens());
    backend = AuthTestBackend((_) async => AuthTestBackend.json(profileJson));
    dependencies.api.dio.httpClientAdapter = backend;
  });
  tearDown(() => dependencies.dispose());

  test(
    'loads authenticated profile including visibility and password state',
    () async {
      final loaded = await dependencies.profile.load();
      expect(loaded.username, 'traveler');
      expect(loaded.email, 'user@example.com');
      expect(loaded.isPublic, isTrue);
      expect(loaded.hasPassword, isTrue);
      expect(backend.requests.single.uri.path, '/api/profile/me');
      expect(
        backend.requests.single.headers['Authorization'],
        startsWith('Bearer '),
      );
    },
  );
  test(
    'rejects older or malformed profile contracts without guessing visibility',
    () async {
      dependencies.api.dio.httpClientAdapter = AuthTestBackend(
        (_) async =>
            AuthTestBackend.json('{"userName":"user","email":"a@b.com"}'),
      );
      await expectLater(
        dependencies.profile.load(),
        throwsA(isA<AuthFailure>()),
      );
    },
  );
  test('updates trimmed name and image using the multipart contract', () async {
    dependencies.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async => AuthTestBackend.json(updatedProfileJson),
    );
    final result = await dependencies.profile.update(
      profile,
      username: ' new_name ',
      image: testProfileImage(),
    );
    final request = backend.requests.single;
    expect(request.method, 'PUT');
    expect(request.uri.path, '/api/profile/update-profile');
    final data = request.data as FormData;
    expect(Map.fromEntries(data.fields), {'Username': 'new_name'});
    expect(data.files.single.key, 'Avatar');
    expect(data.files.single.value.contentType.toString(), 'image/png');
    expect(data.files.single.value.filename, 'avatar.png');
    expect(result.username, 'new_name');
    expect(result.email, profile.email);
  });
  test('visibility uses PATCH and keeps the response authoritative', () async {
    dependencies.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async => AuthTestBackend.json('{"isPublic":false}'),
    );
    final updated = await dependencies.profile.setVisibility(profile, false);
    expect(backend.requests.single.method, 'PATCH');
    expect(backend.requests.single.uri.path, '/api/profile/visibility');
    expect(backend.requests.single.data, {'isPublic': false});
    expect(updated.isPublic, isFalse);
    expect(profile.isPublic, isTrue);
  });
  for (final status in [400, 403, 404, 429, 500]) {
    test(
      'HTTP $status is reported without committing local profile changes',
      () async {
        dependencies.api.dio.httpClientAdapter = AuthTestBackend(
          (_) async => AuthTestBackend.json(
            '{"detail":"Nie zapisano profilu."}',
            status,
          ),
        );
        await expectLater(
          dependencies.profile.update(profile, username: 'new_name'),
          throwsA(isA<AuthFailure>()),
        );
        expect(profile.username, 'traveler');
        expect(dependencies.session.isSignedIn, isTrue);
      },
    );
  }
  test(
    'password change uses protected API and clears revoked local session',
    () async {
      dependencies.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) async => AuthTestBackend.json(''),
      );
      await dependencies.profile.changePassword(
        currentPassword: ' oldPassword1! ',
        newPassword: ' NewPassword1! ',
      );
      expect(backend.requests.single.uri.path, '/api/profile/change-password');
      expect(backend.requests.single.method, 'PUT');
      expect(backend.requests.single.data, {
        'currentPassword': ' oldPassword1! ',
        'newPassword': ' NewPassword1! ',
      });
      expect(store.tokens, isNull);
      expect(dependencies.session.redirectToLogin, isTrue);
      expect(
        dependencies.session.signOutNotice,
        contains('Hasło zostało zmienione'),
      );
    },
  );
  test('first OAuth password omits currentPassword', () async {
    dependencies.api.dio.httpClientAdapter = backend = AuthTestBackend(
      (_) async => AuthTestBackend.json(''),
    );
    await dependencies.profile.changePassword(newPassword: 'Password1!');
    expect(backend.requests.single.data, {'newPassword': 'Password1!'});
  });
  test(
    'logout revokes the exact refresh token without requiring a valid JWT',
    () async {
      dependencies.api.dio.httpClientAdapter = backend = AuthTestBackend(
        (_) async => AuthTestBackend.json(''),
      );
      await dependencies.auth.logout();
      expect(backend.requests.single.uri.path, '/api/authentication/logout');
      expect(backend.requests.single.data, {'refreshToken': 'saved-refresh'});
      expect(
        backend.requests.single.headers.containsKey('Authorization'),
        isFalse,
      );
      expect(store.tokens, isNull);
      expect(dependencies.session.isSignedIn, isFalse);
      expect(dependencies.session.redirectToLogin, isTrue);
    },
  );
  test('offline logout still clears local tokens and reports server revocation failure', () async {
    dependencies.api.dio.httpClientAdapter = AuthTestBackend(
      (request) async => throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionTimeout,
      ),
    );
    await dependencies.auth.logout();
    expect(store.tokens, isNull);
    expect(dependencies.session.isSignedIn, isFalse);
    expect(dependencies.session.signOutNotice, contains('na serwerze'));
  });
  test('logout storage failure stops in-memory session and reports stale disk data', () async {
    store.failClears = true;
    dependencies.api.dio.httpClientAdapter = AuthTestBackend(
      (_) async => AuthTestBackend.json(''),
    );
    await dependencies.auth.logout();
    expect(dependencies.session.isSignedIn, isFalse);
    expect(dependencies.session.signOutNotice, contains('zapisu starej sesji'));
  });
  test(
    'multipart update is cloned and retried once after rotating an expired JWT',
    () async {
      var updates = 0;
      final renewed = testTokens(refresh: 'rotated-refresh');
      dependencies.api.dio.httpClientAdapter = AuthTestBackend((request) async {
        if (request.uri.path.endsWith('/refresh-token')) {
          return AuthTestBackend.json(jsonEncode(renewed.toJson()));
        }
        updates++;
        if (updates == 1) return AuthTestBackend.json('{}', 401);
        expect(
          (request.data as FormData).files.single.value.filename,
          'avatar.png',
        );
        expect(
          request.headers['Authorization'],
          'Bearer ${renewed.accessToken}',
        );
        return AuthTestBackend.json(updatedProfileJson);
      });
      await dependencies.profile.update(
        profile,
        username: 'new_name',
        image: testProfileImage(),
      );
      expect(updates, 2);
    },
  );
  test('avatar URLs allow public HTTPS storage but reject unsafe schemes and credentials', () {
    expect(
      dependencies.profile
          .avatarUri('https://storage.example/avatars/a.png')
          ?.host,
      'storage.example',
    );
    for (final url in [
      'javascript:alert(1)',
      'file:///secret',
      'http://other.test/avatar.png',
      'https://user:pass@example.com/a.png',
      'https://[',
    ]) {
      expect(dependencies.profile.avatarUri(url), isNull);
    }
  });
  test('image validation rejects empty, oversized and disguised uploads', () {
    for (final bytes in [
      Uint8List(0),
      Uint8List(ProfileImage.maxBytes + 1),
      Uint8List.fromList([1, 2, 3]),
    ]) {
      expect(
        () => ProfileImage(name: 'image.png', bytes: bytes),
        throwsA(isA<AuthFailure>()),
      );
    }
    expect(
      () => ProfileImage(name: 'photo.exe', bytes: testProfileImage().bytes),
      throwsA(isA<AuthFailure>()),
    );
    expect(testProfileImage().contentType, 'image/png');
  });
}
