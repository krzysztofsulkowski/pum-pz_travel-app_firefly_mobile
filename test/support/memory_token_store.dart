import 'package:firefly_mobile/core/session/session_tokens.dart';
import 'package:firefly_mobile/core/storage/token_store.dart';

class MemoryTokenStore implements TokenStore {
  SessionTokens? tokens;
  bool failWrites = false;
  bool failClears = false;
  int reads = 0;

  @override
  Future<SessionTokens?> read() async {
    reads++;
    return tokens;
  }

  @override
  Future<void> write(SessionTokens value) async {
    if (failWrites) throw const SessionStorageException();
    tokens = value;
  }

  @override
  Future<void> clear() async {
    if (failClears) throw const SessionStorageException();
    tokens = null;
  }
}
