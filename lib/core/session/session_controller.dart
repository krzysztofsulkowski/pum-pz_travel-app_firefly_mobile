import 'package:flutter/foundation.dart';

import '../storage/token_store.dart';
import 'session_tokens.dart';

class SessionController extends ChangeNotifier {
  SessionController({required this.tokenStore});

  final TokenStore tokenStore;
  SessionTokens? _tokens;
  int _revision = 0;
  int _accountRevision = 0;
  int get accountRevision => _accountRevision;
  Future<void>? _pending;
  Future<void>? _restoring;
  Future<bool>? _refreshing;
  int? _refreshRevision;
  bool _initialized = false;
  bool _disposed = false;
  bool _redirectToLogin = false;
  String? _signOutNotice;
  bool get redirectToLogin => _redirectToLogin;
  String? get signOutNotice => _signOutNotice;
  String? get refreshToken => _tokens?.refreshToken;

  void setSignOutNotice(String notice) {
    _signOutNotice = notice;
    if (!_disposed) notifyListeners();
  }

  String? restorationError;
  Future<SessionTokens> Function(String refreshToken)? refreshTokens;

  bool get isInitialized => _initialized;

  Future<void> restore() => _restoring ??= _restore();

  Future<void> _restore() async {
    if (_initialized) return;
    final revision = _revision;
    try {
      final saved = await tokenStore.read();
      if (saved != null && !_disposed && revision == _revision) {
        if (saved.isAccessTokenValid(DateTime.now())) {
          await _acceptIfCurrent(saved, revision);
        } else {
          await _refresh(saved.refreshToken, revision);
        }
      }
    } catch (_) {
      if (!_disposed && revision == _revision) {
        restorationError = 'Nie udało się przywrócić sesji. Spróbuj ponownie lub przejdź dalej.';
      }
    } finally {
      if (!_disposed && revision == _revision) {
        _initialized = true;
        notifyListeners();
      }
    }
  }

  Future<void> retryRestore() {
    _restoring = null;
    _initialized = false;
    restorationError = null;
    notifyListeners();
    return restore();
  }

  void continueWithoutSession() {
    restorationError = null;
    notifyListeners();
  }

  Future<bool> refreshIfCurrent(int revision) {
    if (revision != _revision || _tokens == null) {
      return Future.value(isSignedIn);
    }
    final pending = _refreshing;
    if (pending != null && _refreshRevision == revision) return pending;
    final next = _refresh(_tokens!.refreshToken, revision);
    _refreshing = next;
    _refreshRevision = revision;
    return next.whenComplete(() {
      if (identical(_refreshing, next)) _refreshing = null;
    });
  }

  Future<bool> _refresh(String refreshToken, int revision) async {
    final refresh = refreshTokens;
    if (refresh == null) {
      await invalidateIfCurrent(revision);
      return false;
    }
    try {
      final tokens = await refresh(refreshToken);
      if (!tokens.isAccessTokenValid(DateTime.now())) {
        throw const SessionRejectedException();
      }
      return await _acceptIfCurrent(tokens, revision);
    } on SessionRejectedException {
      await invalidateIfCurrent(revision);
      return false;
    } on SessionStorageException {
      await invalidateIfCurrent(revision);
      rethrow;
    }
  }

  Future<bool> _acceptIfCurrent(SessionTokens tokens, int revision) async {
    var accepted = false;
    await _serialize(() async {
      if (_disposed || revision != _revision) return;
      await tokenStore.write(tokens);
      if (_disposed) return;
      _tokens = tokens;
      _initialized = true;
      _revision++;
      accepted = true;
      notifyListeners();
    });
    return accepted;
  }

  bool get isSignedIn => _tokens != null;
  String? get accessToken => _tokens?.accessToken;
  int get revision => _revision;

  Future<void> signIn(SessionTokens tokens) {
    return _serialize(() async {
      await tokenStore.write(tokens);
      _tokens = tokens;
      _redirectToLogin = false;
      _accountRevision++;
      _signOutNotice = null;
      _initialized = true;
      _revision++;
      notifyListeners();
    });
  }

  Future<void> signOut({bool redirectToLogin = false, String? notice}) =>
      _serialize(
        () => _clear(redirectToLogin: redirectToLogin, notice: notice),
      );

  Future<void> invalidateIfCurrent(int revision) {
    return _serialize(() async {
      if (_revision == revision) await _clear();
    });
  }

  Future<void> _clear({bool redirectToLogin = false, String? notice}) async {
    _tokens = null;
    _accountRevision++;
    _redirectToLogin = redirectToLogin;
    _signOutNotice = notice;
    _initialized = true;
    restorationError = null;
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

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class SessionRejectedException implements Exception {
  const SessionRejectedException();
}
