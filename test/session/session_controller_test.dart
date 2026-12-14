import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:firefly_mobile/core/storage/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_token_store.dart';

void main() {
  late MemoryTokenStore store;
  late SessionController session;
  final first = SessionTokens(
    accessToken: 'first',
    refreshToken: 'refresh-first',
  );
  final second = SessionTokens(
    accessToken: 'second',
    refreshToken: 'refresh-second',
  );

  setUp(() {
    store = MemoryTokenStore();
    session = SessionController(tokenStore: store);
  });
  tearDown(() => session.dispose());

  test('does not treat saved tokens as a verified session', () async {
    store.tokens = first;
    expect(session.isSignedIn, isFalse);
    expect(store.reads, 0);
  });

  test('persists tokens before exposing the session', () async {
    await session.signIn(first);
    expect(store.tokens, same(first));
    expect(session.isSignedIn, isTrue);
    expect(session.accessToken, 'first');
  });

  test('failed storage write does not create a session', () async {
    store.failWrites = true;
    await expectLater(
      session.signIn(first),
      throwsA(isA<SessionStorageException>()),
    );
    expect(session.isSignedIn, isFalse);
    store.failWrites = false;
    await session.signIn(second);
    expect(session.accessToken, 'second');
  });

  test('serializes competing writes and logout', () async {
    await Future.wait([
      session.signIn(first),
      session.signIn(second),
      session.signOut(),
    ]);
    expect(store.tokens, isNull);
    expect(session.accessToken, isNull);
  });

  test('an old unauthorized response cannot clear a new session', () async {
    await session.signIn(first);
    final oldRevision = session.revision;
    await session.signIn(second);
    await session.invalidateIfCurrent(oldRevision);
    expect(session.accessToken, 'second');
    expect(store.tokens, same(second));
  });

  test('stops using tokens even if deleting storage fails', () async {
    await session.signIn(first);
    store.failClears = true;
    await expectLater(
      session.signOut(),
      throwsA(isA<SessionStorageException>()),
    );
    expect(session.isSignedIn, isFalse);
    expect(session.accessToken, isNull);
  });

  test('rejects incomplete backend responses without exposing tokens', () {
    expect(
      () => SessionTokens.fromJson({'token': 'secret'}),
      throwsFormatException,
    );
    expect(
      () => SessionTokens(accessToken: '', refreshToken: 'secret'),
      throwsFormatException,
    );
  });
}
