import 'package:flutter/foundation.dart';

import '../storage/token_store.dart';
import 'session_tokens.dart';

class SessionController extends ChangeNotifier {
  SessionController({required this.tokenStore});

  final TokenStore tokenStore;
  SessionTokens? _tokens;
  int _revision = 0;
  Future<void>? _pending;

  bool get isSignedIn => _tokens != null;
  String? get accessToken => _tokens?.accessToken;
  int get revision => _revision;

  Future<void> signIn(SessionTokens tokens) {
    return _serialize(() async {
      await tokenStore.write(tokens);
      _tokens = tokens;
      _revision++;
      notifyListeners();
    });
  }

  Future<void> signOut() => _serialize(_clear);

  Future<void> invalidateIfCurrent(int revision) {
    return _serialize(() async {
      if (_revision == revision) await _clear();
    });
  }

  Future<void> _clear() async {
    _tokens = null;
    _revision++;
    notifyListeners();
    await tokenStore.clear();
  }

  Future<void> _serialize(Future<void> Function() operation) {
    final next = (_pending ?? Future<void>.value()).then((_) => operation());
    _pending = next.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return next;
  }
}
