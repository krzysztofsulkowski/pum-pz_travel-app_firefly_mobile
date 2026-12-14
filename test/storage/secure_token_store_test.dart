import 'dart:convert';

import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:firefly_mobile/core/storage/secure_token_store.dart';
import 'package:firefly_mobile/core/storage/token_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({'unrelated': 'keep'}));

  test('stores the whole token pair in one record', () async {
    final store = SecureTokenStore();
    expect(await store.read(), isNull);
    await store.write(
      SessionTokens(accessToken: 'access', refreshToken: 'refresh'),
    );
    final raw = await const FlutterSecureStorage().read(
      key: SecureTokenStore.sessionKey,
    );
    expect(jsonDecode(raw!), {'token': 'access', 'refreshToken': 'refresh'});
    final recovered = await SecureTokenStore().read();
    expect(recovered?.accessToken, 'access');
    expect(recovered?.refreshToken, 'refresh');
    await store.clear();
    expect(await store.read(), isNull);
    expect(await const FlutterSecureStorage().read(key: 'unrelated'), 'keep');
  });

  test(
    'reports corrupted data without returning partial credentials',
    () async {
      FlutterSecureStorage.setMockInitialValues({
        SecureTokenStore.sessionKey: '{"token":"private-value"}',
      });
      await expectLater(
        SecureTokenStore().read(),
        throwsA(isA<SessionStorageException>()),
      );
    },
  );
}
