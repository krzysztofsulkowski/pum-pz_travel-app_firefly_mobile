import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  await integrationDriver(
    onScreenshot: (name, bytes, [args]) async {
      await Directory('.review').create(recursive: true);
      await File('.review/$name.png').writeAsBytes(bytes);
      return true;
    },
    responseDataCallback: (_) async {},
  );
}
