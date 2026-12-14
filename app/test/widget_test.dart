import 'package:boooookkkss/main.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_overrides.dart';

void main() {
  testWidgets('app skeleton builds', (WidgetTester tester) async {
    await tester.pumpWidget(BoooookkkssApp(overrides: appTestOverrides()));
    expect(find.text('HOME'), findsOneWidget);
  });
}
