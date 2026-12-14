// The real app on Windows: the picker (faked to return a fixture path) → BookOpener (hash, engine, database)
// → the reader route shows the book. Run: `flutter test integration_test/open_book_test.dart -d windows`.
import 'dart:io';

import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Open a book: a fixture is recorded and opens in the reader',
    (tester) async {
      final fixture =
          '${Directory.current.parent.path}/fixtures/alice-in-wonderland.epub';
      await tester.pumpWidget(
        BoooookkkssApp(
          overrides: [
            pickBookFileProvider.overrideWithValue(() async => fixture),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
      await _pumpUntil(tester, find.byType(ReaderBody));
      expect(find.textContaining('Alice'), findsWidgets);
    },
    skip: !Platform.isWindows, // T317 covers Android with bundled fixtures
  );
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timed out waiting for $finder');
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
}
