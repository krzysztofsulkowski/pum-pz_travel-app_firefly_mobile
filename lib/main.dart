import 'package:material_ui/material_ui.dart';

import 'app/firefly_app.dart';
import 'app/dependencies.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(FireflyApp(dependencies: AppDependencies.production()));
}
