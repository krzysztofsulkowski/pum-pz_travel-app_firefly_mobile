import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../session/session_tokens.dart';
import 'token_store.dart';

class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(resetOnError: false),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.unlocked_this_device,
              synchronizable: false,
            ),
          );

  static const sessionKey = 'firefly.session.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<SessionTokens?> read() async {
    try {
      final value = await _storage.read(key: sessionKey);
      if (value == null) return null;
      final json = jsonDecode(value);
      if (json is! Map<String, dynamic>) {
        throw const FormatException('Invalid session data.');
      }
      return SessionTokens.fromJson(json);
    } catch (_) {
      throw const SessionStorageException();
    }
  }

  @override
  Future<void> write(SessionTokens tokens) async {
    try {
      await _storage.write(key: sessionKey, value: jsonEncode(tokens.toJson()));
    } catch (_) {
      throw const SessionStorageException();
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: sessionKey);
    } catch (_) {
      throw const SessionStorageException();
    }
  }
}
