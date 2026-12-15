// T715 / DESIGN §12: the background chapter-lengths scan (docs/modules/stats.md) must not cost the reader a frame. Opens a
// real book, scrolls from the first page while the scan runs and reports its duration and the worst frame.
//   flutter drive --profile -d windows --driver=test_driver/integration_test.dart \
//     --target=integration_test/scan_perf_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/features/stats/chapter_lengths_scanner.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final epub in [true, false]) {
    testWidgets(
      '${epub ? 'EPUB' : 'PDF'}: scrolling while the chapter scan runs: no frame over 32 ms',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('bk_scan_');
        final String path;
        if (epub) {
          path = testBook(dir, epub: true);
        } else {
          path = '${dir.path}/long.pdf';
          File(path).writeAsStringSync(generatedLongPdf());
        }
        await pumpApp(tester, dir, () => path);
        final opened = await openAndTime(
          tester,
          find.byKey(HomeScreen.openBookButtonKey),
        );
        final r = opened.reader;
        final watch = Stopwatch()..start();
        final frames = <ui.FrameTiming>[];
        void collect(List<ui.FrameTiming> t) => frames.addAll(t);
        binding.framePolicy =
            LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
        SchedulerBinding.instance.addTimingsCallback(collect);
        int? scanDoneMs;
        try {
          final position = tester
              .state<ScrollableState>(
                find
                    .descendant(
                      of: find.byType(ScrollReaderView),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              )
              .position;
          final done = position.animateTo(
            position.pixels + 1000.0 * 40,
            duration: const Duration(seconds: 40),
            curve: Curves.linear,
          );
          var finished = false;
          done.whenComplete(() => finished = true);
          while (!finished) {
            await tester.pump(const Duration(milliseconds: 50));
            if (scanDoneMs == null &&
                r.container.read(chapterLengthsProvider(r.bookId)).value !=
                    null) {
              scanDoneMs = watch.elapsedMilliseconds;
            }
            // Stop 3 s after the scan finished (or after 40 s).
            if (scanDoneMs != null &&
                watch.elapsedMilliseconds > scanDoneMs + 3000) {
              break;
            }
          }
        } finally {
          SchedulerBinding.instance.removeTimingsCallback(collect);
          binding.framePolicy =
              LiveTestWidgetsFlutterBindingFramePolicy.fadePointers;
        }
        final worst = frames.isEmpty
            ? Duration.zero
            : frames
                  .map(
                    (f) => f.buildDuration > f.rasterDuration
                        ? f.buildDuration
                        : f.rasterDuration,
                  )
                  .reduce((a, b) => a > b ? a : b);
        report(
          'SCAN-SCROLL ${Platform.operatingSystem} ${epub ? 'epub' : 'pdf'}: first page ${opened.firstPageMs} ms, '
          'scan done ${scanDoneMs ?? -1} ms after the first tile, ${frames.length} frames, worst ${worst.inMilliseconds} ms',
        );
        expect(scanDoneMs, isNotNull, reason: 'the scan finished');
        expect(worst, lessThanOrEqualTo(const Duration(milliseconds: 32)));
        await closeReader(tester, r);
      },
      skip: !kProfileMode,
    );
  }
}
