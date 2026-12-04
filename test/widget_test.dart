import 'package:flutter_test/flutter_test.dart';
import 'package:fatherhood/main.dart';

void main() {
  testWidgets('Fatherhood smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const FatherhoodApp());
    expect(find.text('Fatherhood'), findsWidgets);
  });
}
