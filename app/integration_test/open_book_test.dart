// The real app on Windows: the picker (faked to return a fixture path) → BookOpener (hash, engine, database)
// → the reader route shows the book. Run: `flutter test integration_test/open_book_test.dart -d windows`.
import 'dart:io';

import 'dart:ui' as ui;

import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/paged_reader_view.dart';
import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:domain/domain.dart' show ReadingMode;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/harness.dart' show relaxRootFfiBudget;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  relaxRootFfiBudget();

  testWidgets(
    'Open a book: a fixture is recorded and opens in the reader',
    (tester) async {
      final fixture =
          '${Directory.current.parent.path}/fixtures/alice-in-wonderland.epub';
      final support = Directory.systemTemp.createTempSync('bk_open_');
      await tester.pumpWidget(
        BoooookkkssApp(
          overrides: [
            appSupportDirProvider.overrideWith((ref) async => support.path),
            pickBookFileProvider.overrideWithValue(() async => fixture),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
      await _pumpUntil(tester, find.byType(PageTiles));
      await _settle(tester);
      expect(find.byType(PageTiles), findsWidgets);
      final shot = Platform.environment['BK_SCREENSHOT'];
      if (shot != null) await _screenshot(tester, '$shot-1.png');

      // Reader settings change the rendering (T312): a bigger size in another font needs more pages.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(ReaderScreen)),
      );
      final bookId = tester
          .widget<ReaderScreen>(find.byType(ReaderScreen))
          .bookId;
      final controller = container.read(
        readerControllerProvider(bookId).notifier,
      );
      final before = container.read(readerControllerProvider(bookId)).value!;
      await controller.setPrefs(
        before.prefs.copyWith(
          fontId: 'open-dyslexic',
          sizePt: 26,
          lineHeight: 1.9,
        ),
      );
      await _settle(tester);
      final after = container.read(readerControllerProvider(bookId)).value!;
      expect(after.layout!.signature, isNot(before.layout!.signature));
      expect(after.layout!.pageCount, greaterThan(before.layout!.pageCount));
      if (shot != null) await _screenshot(tester, '$shot-2.png');

      // Paged mode (T313) shows the same position one page at a time.
      await controller.setPrefs(after.prefs.copyWith(mode: ReadingMode.paged));
      await _settle(tester);
      expect(find.byType(PagedReaderView), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await _settle(tester);
      if (shot != null) await _screenshot(tester, '$shot-3.png');
    },
    skip: !Platform
        .isWindows, // fixtures only on the desktop; reader_test covers Android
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

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Writes the reader screen to [path] as a PNG (debugging aid: set `BK_SCREENSHOT` to a file path).
Future<void> _screenshot(WidgetTester tester, String path) async {
  RenderObject node = tester.renderObject(find.byType(ReaderScreen));
  while (node is! RenderRepaintBoundary) {
    node = node.parent!;
  }
  final image = await node.toImage();
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}
