// F-RDR-06: in a dark reader theme a PDF page's text is inverted but its images are not. The real app on Windows
// opens a generated PDF (black HELLO + a red image) and the screen's pixels are read back.
// Run: `flutter test integration_test/pdf_dark_theme_test.dart -d windows`.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/main.dart';
import 'package:domain/domain.dart' show FixedFit;
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/harness.dart' show relaxRootFfiBudget;

/// A 400 × 400 pt page: "HELLO" in black Helvetica 72 on the baseline y = 100 (top-left coordinates, so the
/// glyphs sit in about x 20–250, y 48–100) and a red image at (220, 220)–(380, 380).
String _pdf() {
  const content =
      'BT /F1 72 Tf 20 300 Td (HELLO) Tj ET q 160 0 0 160 220 20 cm /Im1 Do Q';
  return '%PDF-1.4\n'
      '1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj\n'
      '2 0 obj <</Type /Pages /Kids [3 0 R] /Count 1>> endobj\n'
      '3 0 obj <</Type /Page /Parent 2 0 R /MediaBox [0 0 400 400] /Contents 4 0 R'
      ' /Resources <</Font <</F1 6 0 R>> /XObject <</Im1 5 0 R>>>>>> endobj\n'
      '4 0 obj <</Length ${content.length}>> stream\n$content\nendstream endobj\n'
      '5 0 obj <</Type /XObject /Subtype /Image /Width 2 /Height 2 /ColorSpace /DeviceRGB /BitsPerComponent 8'
      ' /Filter /ASCIIHexDecode /Length 25>> stream\nFF0000FF0000FF0000FF0000>\nendstream endobj\n'
      '6 0 obj <</Type /Font /Subtype /Type1 /BaseFont /Helvetica>> endobj\n'
      'trailer <</Root 1 0 R>>\n%%EOF\n';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  relaxRootFfiBudget();

  testWidgets(
    'Ink inverts PDF text and keeps the image; Paper leaves both',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('bk_pdf_');
      final file = File('${dir.path}/hello.pdf')..writeAsStringSync(_pdf());
      await tester.pumpWidget(
        BoooookkkssApp(
          overrides: [
            appSupportDirProvider.overrideWith((ref) async => dir.path),
            pickBookFileProvider.overrideWithValue(() async => file.path),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
      await _pumpUntil(tester, find.byType(PageTiles));

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ReaderScreen)),
      );
      final bookId = tester
          .widget<ReaderScreen>(find.byType(ReaderScreen))
          .bookId;
      final controller = container.read(
        readerControllerProvider(bookId).notifier,
      );
      ReaderState state() =>
          container.read(readerControllerProvider(bookId)).value!;
      // The whole page on screen.
      await controller.setPrefs(state().prefs.copyWith(fit: FixedFit.page));
      await _settle(tester);

      expect(state().prefs.themeId, 'ink');
      final ink = await _sample(tester);
      expect(
        ink.image,
        _near(255, 0, 0),
        reason: 'the image keeps its colours',
      );
      expect(
        ink.lightText,
        greaterThan(100),
        reason: 'black text is drawn light',
      );
      expect(ink.blackText, 0, reason: 'no uninverted text');
      expect(ink.background, _near(0x14, 0x13, 0x12), reason: 'Ink background');

      await controller.setPrefs(state().prefs.copyWith(themeId: 'paper'));
      await _settle(tester);
      final paper = await _sample(tester);
      expect(paper.image, _near(255, 0, 0));
      expect(
        paper.blackText,
        greaterThan(100),
        reason: 'text stays dark in Paper',
      );
    },
    skip: !Platform
        .isWindows, // fixtures only on the desktop; reader_test covers Android
  );
}

Matcher _near(int r, int g, int b) => predicate<List<int>>(
  (p) =>
      (p[0] - r).abs() <= 12 &&
      (p[1] - g).abs() <= 12 &&
      (p[2] - b).abs() <= 12,
  'near ($r, $g, $b)',
);

/// Reads the screen: the image's centre, the theme background left of the text, and in the text's box the
/// number of light (all channels > 200) and black (all < 10) pixels.
Future<({List<int> image, List<int> background, int lightText, int blackText})>
_sample(WidgetTester tester) async {
  final view = find.byType(ScrollReaderView);
  final origin = tester.getTopLeft(view);
  final size = tester.getSize(view);
  final scale = size.height / 400; // fit page: the page is as tall as the view
  final left = origin.dx + (size.width - 400 * scale) / 2;
  Offset at(double x, double y) =>
      Offset(left + x * scale, origin.dy + y * scale);

  RenderObject node = tester.renderObject(view);
  while (node is! RenderRepaintBoundary || node.debugNeedsPaint) {
    node = node.parent!;
  }
  final boundary = node;
  final shift = boundary.localToGlobal(Offset.zero);
  final ratio = tester.view.devicePixelRatio;
  final image = await boundary.toImage(pixelRatio: ratio);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final w = image.width;
  List<int> px(Offset p) {
    final x = ((p.dx - shift.dx) * ratio).round(),
        y = ((p.dy - shift.dy) * ratio).round();
    final i = (y * w + x) * 4;
    return [bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2)];
  }

  var light = 0, black = 0;
  for (var y = 52.0; y < 98; y += 1) {
    for (var x = 22.0; x < 245; x += 1) {
      final p = px(at(x, y));
      if (p.every((c) => c > 200)) light++;
      if (p.every((c) => c < 10)) black++;
    }
  }
  final result = (
    image: px(at(300, 300)),
    background: px(at(10, 200)),
    lightText: light,
    blackText: black,
  );
  debugPrint('sample $result');
  return result;
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) fail('timed out waiting for $finder');
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
