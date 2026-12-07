import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const FireflyApp());
}

class FireflyApp extends StatelessWidget {
  const FireflyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Firefly',
      home: Scaffold(body: Center(child: Text('Firefly'))),
    );
  }
}