import 'package:material_ui/material_ui.dart';

class FireflyApp extends StatelessWidget {
  const FireflyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Firefly',
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: Center(child: Text('Firefly'))),
    );
  }
}
