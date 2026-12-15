// Auto-scroll under the frame budget (T737, DESIGN §12): 30 s of auto-scroll at its fastest step through a real
// book in a profile build: no frame over 32 ms, and the tile cache stays under its cap. Desktop:
//   flutter drive --profile -d windows --driver=test_driver/integration_test.dart \
//     --target=integration_test/autoscroll_perf_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boooookkkss/features/reader/auto_scroll.dart';
import 'package:boooookkkss/features/reader/auto_scroll_controller.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/books.dart';
import 'support/harness.dart';

const _duration = Duration(seconds: 30);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final epub in [true, false]) {
    testWidgets(
      '${epub ? 'EPUB' : 'PDF'}: 30 s auto-scroll at 3x: no frame over 32 ms, tile cache under its cap',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('bk_autoscroll_');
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
        await settle(tester);

        final frames = <ui.FrameTiming>[];
        void collect(List<ui.FrameTiming> t) => frames.addAll(t);
        var maxCache = 0;
        binding.framePolicy =
            LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
        SchedulerBinding.instance.addTimingsCallback(collect);
        final auto = r.container.read(autoScrollProvider(r.bookId).notifier)
          ..setStep(AutoScrollState.speedSteps.length - 1)
          ..start();
        try {
          final watch = Stopwatch()..start();
          while (watch.elapsed < _duration) {
            await tester.pump(const Duration(milliseconds: 100));
            if (r.tiles.bytes > maxCache) maxCache = r.tiles.bytes;
          }
          expect(
            r.container.read(autoScrollProvider(r.bookId)).running,
            isTrue,
            reason: 'it must still be scrolling after 30 s',
          );
        } finally {
          auto.stop();
          SchedulerBinding.instance.removeTimingsCallback(collect);
          binding.framePolicy =
              LiveTestWidgetsFlutterBindingFramePolicy.fadePointers;
        }
        final moved = r.state.position;

        int ms(Duration d) => d.inMicroseconds ~/ 1000;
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
          'AUTOSCROLL ${Platform.operatingSystem} ${epub ? 'epub' : 'pdf'}: ${frames.length} frames in ${_duration.inSeconds} s; '
          'worst ${ms(worst)} ms; tile cache max ${(maxCache / 1048576).toStringAsFixed(1)} MB '
          'of ${(r.tiles.capBytes / 1048576).toStringAsFixed(0)} MB; reached $moved',
        );
        expect(frames.length, greaterThan(_duration.inSeconds * 30));
        expect(worst, lessThanOrEqualTo(const Duration(milliseconds: 32)));
        expect(maxCache, lessThanOrEqualTo(r.tiles.capBytes));
        await closeReader(tester, r);
      },
      skip: !kProfileMode,
    );
  }
}
