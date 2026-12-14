// F-RDR-01 / DESIGN §12: 30 s of continuous scrolling through a real book in a profile build: no frame over
// 32 ms, and the tile cache stays under its cap. Desktop:
//   flutter drive --profile -d windows --driver=test_driver/integration_test.dart \
//     --target=integration_test/scroll_perf_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';

/// Scroll speed, logical pixels per second (a brisk, steady read-skim).
const _speed = 1000.0;
const _duration = Duration(seconds: 30);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final epub in [true, false]) {
    testWidgets(
      '${epub ? 'EPUB' : 'PDF'}: 30 s scroll: no frame over 32 ms, tile cache under its cap',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('bk_scroll_');
        final String path;
        if (epub) {
          path = testBook(dir, epub: true);
        } else {
          path = '${dir.path}/long.pdf'; // the PDF fixtures are a page or two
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
        try {
          final scrollable = tester.state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(ScrollReaderView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          final position = scrollable.position;
          final done = position.animateTo(
            position.pixels + _speed * _duration.inSeconds,
            duration: _duration,
            curve: Curves.linear,
          );
          var finished = false;
          done.whenComplete(() => finished = true);
          while (!finished) {
            await tester.pump(const Duration(milliseconds: 100));
            if (r.tiles.bytes > maxCache) maxCache = r.tiles.bytes;
          }
          await tester.pump(const Duration(milliseconds: 500));
        } finally {
          SchedulerBinding.instance.removeTimingsCallback(collect);
          binding.framePolicy =
              LiveTestWidgetsFlutterBindingFramePolicy.fadePointers;
        }

        int ms(Duration d) => d.inMicroseconds ~/ 1000;
        final build = [for (final f in frames) f.buildDuration.inMicroseconds]
          ..sort();
        final raster = [for (final f in frames) f.rasterDuration.inMicroseconds]
          ..sort();
        final worst = frames.isEmpty
            ? Duration.zero
            : frames
                  .map(
                    (f) => f.buildDuration > f.rasterDuration
                        ? f.buildDuration
                        : f.rasterDuration,
                  )
                  .reduce((a, b) => a > b ? a : b);
        String pct(List<int> v, double p) => v.isEmpty
            ? '-'
            : (v[((v.length - 1) * p).round()] / 1000).toStringAsFixed(1);
        report(
          'SCROLL ${Platform.operatingSystem} ${epub ? 'epub' : 'pdf'}: ${frames.length} frames in ${_duration.inSeconds} s; '
          'build p50 ${pct(build, .5)} p99 ${pct(build, .99)} max ${pct(build, 1)} ms; '
          'raster p50 ${pct(raster, .5)} p99 ${pct(raster, .99)} max ${pct(raster, 1)} ms; '
          'worst ${ms(worst)} ms; tile cache max ${(maxCache / 1048576).toStringAsFixed(1)} MB '
          'of ${(r.tiles.capBytes / 1048576).toStringAsFixed(0)} MB',
        );
        expect(frames.length, greaterThan(_duration.inSeconds * 30));
        expect(worst, lessThanOrEqualTo(const Duration(milliseconds: 32)));
        expect(maxCache, lessThanOrEqualTo(r.tiles.capBytes));
        await closeReader(tester, r);
      },
      skip: !kProfileMode,
    ); // frame times mean something only in a profile build
  }
}
