import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../session/session_controller.dart';
import '../storage/token_store.dart';

class JwtInterceptor extends Interceptor {
  JwtInterceptor({
    required this.config,
    required this.session,
    required this.dio,
  });

  final AppConfig config;
  final SessionController session;
  final Dio dio;

  static const requiresAuth = 'requiresAuth';
  static const _sessionRevision = 'fireflySessionRevision';
  static const _retried = 'fireflySessionRetried';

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
        if (revision != session.revision) {
          handler.next(err);
          return;
        }
        if (err.requestOptions.extra[_retried] != true &&
            await session.refreshIfCurrent(revision) &&
            session.isSignedIn) {
          if (session.revision != revision + 1) {
            handler.next(err);
            return;
          }
          err.requestOptions.extra[_retried] = true;
          final data = err.requestOptions.data;
          if (data is FormData) err.requestOptions.data = data.clone();
          try {
            handler.resolve(await dio.fetch<dynamic>(err.requestOptions));
          } on DioException catch (retryError) {
            handler.reject(retryError);
          }
          return;
        }
        await session.invalidateIfCurrent(revision);
      } on SessionStorageException {
        handler.reject(
          DioException(
            requestOptions: err.requestOptions,
            error: const SessionStorageException(),
          ),
        );
        return;
      } catch (_) {
        handler.next(err);
        return;
      }
    }
    handler.next(err);
  }
}
