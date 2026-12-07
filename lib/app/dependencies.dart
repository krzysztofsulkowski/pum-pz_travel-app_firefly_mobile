import '../core/config/app_config.dart';
import '../core/session/session_controller.dart';

class AppDependencies {
  AppDependencies({required this.config, required this.session});

  final AppConfig config;
  final SessionController session;

  void dispose() {
    session.dispose();
  }
}
