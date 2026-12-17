import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_token_store.dart';

void main() {
  testWidgets('starts Firefly', (tester) async {
    final dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://api.firefly.test/api/'),
      session: SessionController(tokenStore: MemoryTokenStore()),
    );
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    expect(find.text('Firefly'), findsOneWidget);
    expect(find.text('Jedna podróż,\njeden świetlik'), findsOneWidget);
  });
}
