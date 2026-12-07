import 'package:material_ui/material_ui.dart';

import 'theme/app_theme.dart';

class FireflyApp extends StatelessWidget {
  const FireflyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Firefly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const Scaffold(body: Center(child: Text('Firefly'))),
    );
  }
}
