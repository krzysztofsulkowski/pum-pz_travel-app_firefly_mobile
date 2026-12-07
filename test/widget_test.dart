import 'package:firefly_mobile/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('starts Firefly', (tester) async {
    await tester.pumpWidget(const FireflyApp());
    expect(find.text('Firefly'), findsOneWidget);
  });
}