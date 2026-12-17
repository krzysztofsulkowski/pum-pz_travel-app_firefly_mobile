import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/session/session_controller.dart';
import '../core/storage/secure_token_store.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/data/profile_image_picker.dart';

class AppDependencies {
  AppDependencies({
    required this.config,
    required this.session,
    this.profileImagePicker,
  }) : api = ApiClient(config: config, session: session);

  factory AppDependencies.production() {
    return AppDependencies(
      config: AppConfig.fromEnvironment(),
      session: SessionController(tokenStore: SecureTokenStore()),
    );
  }

  final AppConfig config;
  final SessionController session;
  final ApiClient api;
  final ProfileImagePicker? profileImagePicker;
  late final AuthRepository auth = AuthRepository(
    dio: api.dio,
    session: session,
  );

  void dispose() {
    api.dispose();
    session.dispose();
  }

  late final ProfileRepository profile = ProfileRepository(
    dio: api.dio,
    session: session,
  );
}
