import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../session/session_controller.dart';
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
    dio.interceptors.add(JwtInterceptor(config: config, session: session));
  }

  late final Dio dio;

  void dispose() => dio.close(force: true);
}
