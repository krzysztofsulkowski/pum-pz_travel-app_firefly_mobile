import 'package:material_ui/material_ui.dart';

import 'app/firefly_app.dart';
import 'app/dependencies.dart';
import 'core/config/app_config.dart';
import 'core/session/session_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    FireflyApp(
      dependencies: AppDependencies(
        config: AppConfig.fromEnvironment(),
        session: SessionController(),
      ),
    ),
  );
}
