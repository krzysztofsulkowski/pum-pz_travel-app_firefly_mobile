import '../session/session_tokens.dart';

abstract interface class TokenStore {
  Future<SessionTokens?> read();
  Future<void> write(SessionTokens tokens);
  Future<void> clear();
}

class SessionStorageException implements Exception {
  const SessionStorageException();

  @override
  String toString() => 'Session storage is unavailable.';
}
