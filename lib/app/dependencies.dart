import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/session/session_controller.dart';
import '../core/storage/secure_token_store.dart';

class AppDependencies {
  AppDependencies({required this.config, required this.session})
    : api = ApiClient(config: config, session: session);

  factory AppDependencies.production() {
    return AppDependencies(
      config: AppConfig.fromEnvironment(),
      session: SessionController(tokenStore: SecureTokenStore()),
    );
  }

  final AppConfig config;
  final SessionController session;
  final ApiClient api;

  void dispose() {
    api.dispose();
    session.dispose();
  }
}
