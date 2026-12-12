import 'package:boooookkkss/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app skeleton builds', (WidgetTester tester) async {
    await tester.pumpWidget(const BoooookkkssApp());
    expect(find.text('boooookkkss'), findsOneWidget);
  });
}
