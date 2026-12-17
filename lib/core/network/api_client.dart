import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../session/session_controller.dart';
import '../session/session_tokens.dart';
import 'jwt_interceptor.dart';

class ApiClient {
  ApiClient({required AppConfig config, required SessionController session}) {
    dio = Dio(
      BaseOptions(
        baseUrl: config.apiBaseUri.toString(),
        connectTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        followRedirects: false,
        headers: {'Accept': 'application/json'},
      ),
    );
    session.refreshTokens = (refreshToken) async {
      try {
        final response = await dio.post<dynamic>(
          'authentication/refresh-token',
          data: {'refreshToken': refreshToken},
          options: Options(extra: {JwtInterceptor.requiresAuth: false}),
        );
        final data = response.data;
        if (data is! Map<String, dynamic>) {
          throw const SessionRejectedException();
        }
        return SessionTokens.fromJson(data);
      } on FormatException {
        throw const SessionRejectedException();
      } on DioException catch (error) {
        if ({400, 401, 403}.contains(error.response?.statusCode)) {
          throw const SessionRejectedException();
        }
        rethrow;
      }
    };
    dio.interceptors.add(
      JwtInterceptor(config: config, session: session, dio: dio),
    );
  }

  late final Dio dio;

  void dispose() => dio.close(force: true);
}
