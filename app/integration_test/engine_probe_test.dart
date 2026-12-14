// Tracer bullet (T106): the real app, on Windows, opens a fixture through reader_ffi + libreader and
// shows page 1 as tiles. Run: `flutter test integration_test/engine_probe_test.dart -d windows`.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:boooookkkss/dev/engine_probe.dart';
import 'package:boooookkkss/dev/engine_probe_screen.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('EPUB: page 1 laid out at 400×600 pt shows as tiles', (
    tester,
  ) async {
    // Not pride-and-prejudice.epub: MuPDF lays it out with a blank page 0 before the cover
    // (native/libreader/tests/lr_tests.c; ticket 109 picks the real cover).
    final page = await _openThroughApp(tester, 'alice-in-wonderland.epub');
    expect(page.info.reflowable, isTrue);
    expect(page.pageCount, greaterThan(1));
    expect(page.pageSizePt, const Size(400, 600));
    await _expectShownPage(tester, page);
  });

  testWidgets('PDF: page 1 shows as tiles', (tester) async {
    final page = await _openThroughApp(tester, 'text-outline.pdf');
    expect(page.info.reflowable, isFalse);
    expect(page.pageCount, 3);
    await _expectShownPage(tester, page);
  });
}

/// Starts the app, opens the dev probe route, taps [fixture] and waits until page 1 is shown.
Future<ProbedPage> _openThroughApp(WidgetTester tester, String fixture) async {
  final controller = EngineProbeController();
  addTearDown(controller.shutdown);

  await tester.pumpWidget(const BoooookkkssApp());
  await tester.pump();
  unawaited(
    GoRouter.of(tester.element(find.byType(HomeScreen)))
        .push<void>(engineProbeRoute, extra: controller),
  );
  await _pumpUntil(tester, find.text(fixture));
  await tester.tap(find.text(fixture));
  await _pumpUntil(
    tester,
    find.byKey(EngineProbeScreen.pageKey),
    orFail: find.byKey(EngineProbeScreen.errorKey),
  );
  final state = controller.state;
  expect(state, isA<ProbeShown>());
  state as ProbeShown;
  expect(state.path, endsWith(fixture));
  return state.page;
}

/// Asserts the tiles on screen cover the whole page and are not blank paper.
Future<void> _expectShownPage(WidgetTester tester, ProbedPage page) async {
  final widthPx = (page.pageSizePt.width * page.scale).ceil();
  final heightPx = (page.pageSizePt.height * page.scale).ceil();
  final cols = (widthPx / probeTileSize).ceil();
  final rows = (heightPx / probeTileSize).ceil();

  final shown = tester
      .widgetList<RawImage>(
        find.descendant(
          of: find.byKey(EngineProbeScreen.pageKey),
          matching: find.byType(RawImage),
        ),
      )
      .map((w) => w.image)
      .toList();
  expect(shown, hasLength(cols * rows));
  expect(shown.length, greaterThan(1));
  expect(shown, everyElement(isNotNull));

  var area = 0;
  var ink = 0;
  for (final image in shown.cast<ui.Image>()) {
    area += image.width * image.height;
    ink += await _inkPixels(image);
  }
  expect(area, widthPx * heightPx, reason: 'tiles cover the page exactly');
  expect(ink, greaterThan(0), reason: 'page 1 is not blank paper');
  expect(find.text('page 1 of ${page.pageCount}'), findsOneWidget);
}

/// Pixels that are not the probe's paper colour (the [probeTheme] background).
Future<int> _inkPixels(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  final bytes = Uint8List.sublistView(data!);
  final paper = probeTheme.background.toARGB32();
  final pr = (paper >> 16) & 0xFF, pg = (paper >> 8) & 0xFF, pb = paper & 0xFF;
  var ink = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    if ((bytes[i] - pr).abs() > 4 ||
        (bytes[i + 1] - pg).abs() > 4 ||
        (bytes[i + 2] - pb).abs() > 4) {
      ink++;
    }
  }
  return ink;
}

/// Pumps real frames until [finder] matches; fails early if [orFail] matches, or after [timeout].
Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Finder? orFail,
  Duration timeout = const Duration(seconds: 60),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (true) {
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
    if (orFail != null && orFail.evaluate().isNotEmpty) {
      final text = tester.widget<Text>(orFail).data;
      fail('probe failed: $text');
    }
    if (DateTime.now().isAfter(deadline)) {
      fail('timed out waiting for $finder');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
