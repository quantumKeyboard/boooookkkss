// T521 (M5 review D4): the open and scroll budgets (DESIGN §12) with highlights present. With annotations, every page
// on screen loads its page text and each chapter is verified against its stored quotes; both use the engine (doc
// mutex) that tiles need. Profile build only:
//   flutter drive --profile -d windows --driver=test_driver/integration_test.dart \
//     --target=integration_test/annotations_perf_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boooookkkss/features/annotations/annotation_actions.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/main.dart';
import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';

const _speed = 1000.0;
const _duration = Duration(seconds: 30);

/// `--dart-define=BK_ANNPERF_COUNT=0` measures the same flow without highlights (the baseline).
const _highlights = int.fromEnvironment('BK_ANNPERF_COUNT', defaultValue: 50);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final oneChapter in [false, true]) {
    final name = oneChapter ? 'one-chapter.epub' : 'P&P';
    testWidgets(
      '$name with $_highlights highlights: cached open within budget, 30 s scroll under 32 ms a frame',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('bk_annperf_');
        final String path;
        if (oneChapter) {
          path = '${Directory.current.parent.path}/fixtures/one-chapter.epub';
          if (!File(path).existsSync()) {
            markTestSkipped('fixtures/one-chapter.epub is not on this machine');
            return;
          }
        } else {
          path = testBook(dir, epub: true);
        }
        await pumpApp(tester, dir, () => path);
        var opened = await openAndTime(
          tester,
          find.byKey(HomeScreen.openBookButtonKey),
        );
        var r = opened.reader;
        await settle(tester);

        // 50 highlights over the first ~30,000 px the scroll will cross, captured from the real chapter text.
        final db = await r.container.read(appDatabaseProvider.future);
        final doc = r.state.doc;
        final layout = r.state.layout!;
        final lastPage = (layout.pageCount - 1).clamp(0, 45);
        for (var i = 0; i < _highlights; i++) {
          final page = (lastPage * i / _highlights).floor();
          final text = await layout.text.get(page);
          final glyphs = text.glyphs.where((g) => g.box.width > 0).toList();
          if (glyphs.length < 60) continue;
          final g0 = glyphs[glyphs.length ~/ 3],
              g1 = glyphs[glyphs.length ~/ 3 + 40];
          final range = await captureRange(
            doc,
            Anchor(bookId: r.bookId, chapter: g0.chapter, offset: g0.offset),
            Anchor(
              bookId: r.bookId,
              chapter: g1.chapter,
              offset: g1.offset + 1,
            ),
          );
          await db.annotations.add(
            bookId: r.bookId,
            kind: i.isEven ? AnnotationKind.highlight : AnnotationKind.note,
            note: i.isEven ? null : 'note $i',
            range: range,
          );
        }
        final count = (await db.annotations.watchBook(r.bookId).first).length;
        report('ANNPERF $name: $count highlights over pages 0–$lastPage');

        // Reopen at the start on the cached layout.
        r.controller.goTo(Anchor(bookId: r.bookId, chapter: 0, offset: 0));
        await settle(tester);
        await r.controller.flushPosition();
        await closeReader(tester, r);
        opened = await openAndTime(
          tester,
          find.byKey(HomeScreen.openBookButtonKey),
        );
        r = opened.reader;
        report(
          'ANNPERF ${Platform.operatingSystem} $name reopen (cached layout, $count highlights): '
          'first page ${opened.firstPageMs} ms, first tile ${opened.firstTileMs} ms',
        );
        await settle(tester);

        // 30 s scroll through the highlighted pages.
        final frames = <ui.FrameTiming>[];
        void collect(List<ui.FrameTiming> t) => frames.addAll(t);
        var blankChecks = 0, blank = 0;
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
            blankChecks++;
            if (r.tiles.bytes == 0) blank++;
          }
          await tester.pump(const Duration(milliseconds: 500));
        } finally {
          SchedulerBinding.instance.removeTimingsCallback(collect);
          binding.framePolicy =
              LiveTestWidgetsFlutterBindingFramePolicy.fadePointers;
        }
        final worst = frames
            .map(
              (f) => f.buildDuration > f.rasterDuration
                  ? f.buildDuration
                  : f.rasterDuration,
            )
            .reduce((a, b) => a > b ? a : b);
        final build = [for (final f in frames) f.buildDuration.inMicroseconds]
          ..sort();
        report(
          'ANNPERF ${Platform.operatingSystem} $name scroll with highlights: ${frames.length} frames in '
          '${_duration.inSeconds} s; build p99 ${(build[(build.length * .99).floor()] / 1000).toStringAsFixed(1)} ms; '
          'worst ${worst.inMilliseconds} ms; empty tile cache in $blank of $blankChecks samples',
        );
        // DESIGN §12's 400 ms holds for P&P. The one-chapter book takes ~940 ms with or without highlights (its
        // 733k-unit chapter text is rebuilt on open: T525, owner decision); highlights add ~10 ms. Guard against it
        // getting worse.
        expect(opened.firstPageMs, lessThan(oneChapter ? 1200 : 400));
        expect(frames.length, greaterThan(_duration.inSeconds * 30));
        expect(worst, lessThanOrEqualTo(const Duration(milliseconds: 32)));
        await closeReader(tester, r);
      },
      skip: !kProfileMode,
    );
  }
}
