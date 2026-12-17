import 'package:dio/dio.dart';

import '../../../core/network/jwt_interceptor.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_tokens.dart';
import '../../../core/storage/token_store.dart';

class AuthRepository {
  AuthRepository({required this.dio, required this.session});

  final Dio dio;
  final SessionController session;

  Future<void> login({required String email, required String password}) async {
    final response = await _post('login', {
      'identifier': email.trim(),
      'password': password,
    });
    try {
      final data = response.data;
      if (data is! Map<String, dynamic>) throw const FormatException();
      final tokens = SessionTokens.fromJson(data);
      await session.signIn(tokens);
    } on FormatException {
      throw const AuthFailure(
        'Serwer zwrócił nieprawidłowe dane sesji. Spróbuj ponownie.',
      );
    } on SessionStorageException {
      throw const AuthFailure(
        'Nie udało się bezpiecznie zapisać sesji. Spróbuj ponownie.',
      );
    }
  }

  Future<void> register({
    required String email,
    required String username,
    required String password,
  }) async {
    await _post('register', {
      'email': email.trim(),
      'username': username.trim(),
      'password': password,
    });
  }

  Future<void> forgotPassword({required String email}) async {
    await _post('forgot-password', {'email': email.trim()});
  }

  Future<void> logout() async {
    final token = session.refreshToken;
    String? notice;
    try {
      if (token != null) await _post('logout', {'refreshToken': token});
    } on AuthFailure {
      notice = 'Wylogowano z urządzenia. Nie udało się potwierdzić unieważnienia sesji na serwerze.';
    } finally {
      try {
        await session.signOut(redirectToLogin: true, notice: notice);
      } on SessionStorageException {
        session.setSignOutNotice(
          '${notice ?? 'Wylogowano z urządzenia.'} Nie udało się usunąć zapisu starej sesji.',
        );
      }
    }
  }

  Future<PasswordResetResult> resetPassword({
    required String email,
    required String token,
    required String newPassword,
  }) async {
    await _post('reset-password', {
      'email': email.trim(),
      'token': token,
      'newPassword': newPassword,
    });
    try {
      await session.signOut();
      return PasswordResetResult.success;
    } on SessionStorageException {
      return PasswordResetResult.sessionStorageUnavailable;
    }
  }

  Future<Response<dynamic>> _post(
    String action,
    Map<String, String> data,
  ) async {
    try {
      return await dio.post<dynamic>(
        'authentication/$action',
        data: data,
        options: Options(extra: {JwtInterceptor.requiresAuth: false}),
      );
    } on DioException catch (error) {
      throw AuthFailure.fromDio(error);
    }
  }
}

enum PasswordResetResult { success, sessionStorageUnavailable }

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  factory AuthFailure.fromDio(DioException error) {
    final status = error.response?.statusCode;
    if (status == 429) {
      return const AuthFailure(
        'Zbyt wiele prób. Odczekaj chwilę i spróbuj ponownie.',
      );
    }
    if (status == null) {
      return const AuthFailure(
        'Nie udało się połączyć z serwerem. Sprawdź połączenie i spróbuj ponownie.',
      );
    }
    if (status >= 500) {
      return const AuthFailure(
        'Serwer jest chwilowo niedostępny. Spróbuj ponownie później.',
      );
    }
    final data = error.response?.data;
    if (data is Map) {
      final messages = <String>[];
      final detail = data['detail'];
      if (detail is String && detail.trim().isNotEmpty) messages.add(detail);
      final errors = data['errors'];
      if (errors is Map) {
        for (final value in errors.values) {
          if (value is List) {
            messages.addAll(
              value.whereType<String>().where((s) => s.trim().isNotEmpty),
            );
          }
        }
      }
      if (messages.isNotEmpty) return AuthFailure(messages.toSet().join('\n'));
    }
    return const AuthFailure(
      'Nie udało się wykonać operacji. Sprawdź dane i spróbuj ponownie.',
    );
  }

  @override
  String toString() => 'Authentication failed.';
}
