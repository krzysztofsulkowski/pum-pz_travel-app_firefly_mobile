import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../session/session_controller.dart';
import '../storage/token_store.dart';

class JwtInterceptor extends Interceptor {
  JwtInterceptor({required this.config, required this.session});

  final AppConfig config;
  final SessionController session;

  static const requiresAuth = 'requiresAuth';
  static const _sessionRevision = 'fireflySessionRevision';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers.removeWhere(
      (key, value) => key.toLowerCase() == 'authorization',
    );
    options.extra.remove(_sessionRevision);
    options.followRedirects = false;

    if (options.path.startsWith('/') || !config.trusts(options.uri)) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.cancel,
          error: 'Request destination is outside Firefly API.',
        ),
      );
      return;
    }

    final token = session.accessToken;
    if (options.extra[requiresAuth] != false && token != null) {
      options.headers['Authorization'] = 'Bearer $token';
      options.extra[_sessionRevision] = session.revision;
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final revision = err.requestOptions.extra[_sessionRevision];
    if (err.response?.statusCode == 401 && revision is int) {
      try {
        await session.invalidateIfCurrent(revision);
      } on SessionStorageException {
        handler.reject(
          DioException(
            requestOptions: err.requestOptions,
            error: const SessionStorageException(),
          ),
        );
        return;
      }
    }
    handler.next(err);
  }
}
