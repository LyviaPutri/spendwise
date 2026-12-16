
import 'package:flutter_test/flutter_test.dart';
import 'package:spendwise/app.dart';

void main() {
  testWidgets('SpendWise app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SpendWiseApp());

    expect(find.text('SpendWise'), findsOneWidget);
  });
}
