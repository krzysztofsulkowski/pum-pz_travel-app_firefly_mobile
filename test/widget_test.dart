import 'package:firefly_mobile/app/firefly_app.dart';
import 'package:firefly_mobile/app/dependencies.dart';
import 'package:firefly_mobile/core/config/app_config.dart';
import 'package:firefly_mobile/core/session/session_controller.dart';
import 'package:firefly_mobile/core/storage/secure_token_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts Firefly', (tester) async {
    final dependencies = AppDependencies(
      config: AppConfig(apiBaseUrl: 'https://api.firefly.test/api/'),
      session: SessionController(tokenStore: SecureTokenStore()),
    );
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(FireflyApp(dependencies: dependencies));
    await tester.pumpAndSettle();
    expect(find.text('Firefly'), findsOneWidget);
    expect(find.text('Logowanie'), findsOneWidget);
  });
}
