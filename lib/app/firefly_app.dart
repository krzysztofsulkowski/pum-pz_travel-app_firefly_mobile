import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'dependencies.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class FireflyApp extends StatefulWidget {
  const FireflyApp({required this.dependencies, super.key});

  final AppDependencies dependencies;

  @override
  State<FireflyApp> createState() => _FireflyAppState();
}

class _FireflyAppState extends State<FireflyApp> {
  @override
  void initState() {
    super.initState();
    widget.dependencies.session.restore();
  }

  late final GoRouter _router = createAppRouter(
    widget.dependencies.session,
    widget.dependencies.auth,
    profile: widget.dependencies.profile,
    imagePicker: widget.dependencies.profileImagePicker,
    trips: widget.dependencies.trips,
    community: widget.dependencies.community,
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Firefly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: _router,
    );
  }
}
