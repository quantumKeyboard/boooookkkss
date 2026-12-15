// T611: the scroll budget (DESIGN §12) with 100 saved words underlined (F-VOC-03). Every page on screen already loads
// its text for highlights; underlines add the word split, the set match and one lemma batch per page to the real
// dictionary's worker isolate. Profile build only:
//   flutter drive --profile -d windows --driver=test_driver/integration_test.dart \
//     --target=integration_test/vocab_perf_test.dart
// Compare with annotations_perf_test.dart (T521) and `BK_VOCABPERF_COUNT=0` (the same flow without saved words).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/dictionary/underline_painter.dart';
import 'package:boooookkkss/features/dictionary/vocab_underlines.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter/foundation.dart' show kProfileMode;
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';

const _speed = 1000.0;
const _duration = Duration(seconds: 30);
const _saved = int.fromEnvironment('BK_VOCABPERF_COUNT', defaultValue: 100);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('P&P with $_saved saved words: 30 s scroll under 32 ms a frame', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('bk_vocabperf_');
    final path = testBook(dir, epub: true);
    await pumpApp(tester, dir, () => path);
    final opened = await openAndTime(
      tester,
      find.byKey(HomeScreen.openBookButtonKey),
    );
    final r = opened.reader;
    await settle(tester);

    // The 100 commonest words (3+ letters) of the pages the scroll will cross: the worst case for underlines.
    final layout = r.state.layout!;
    final lastPage = (layout.pageCount - 1).clamp(0, 45);
    final counts = <String, int>{};
    for (var p = 0; p <= lastPage; p++) {
      final text = await layout.text.get(p);
      for (final w in pageWords(text)) {
        if (w.lower.length >= 3) counts[w.lower] = (counts[w.lower] ?? 0) + 1;
      }
    }
    final words =
        (counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!)))
            .take(_saved)
            .toList();
    final db = await r.container.read(appDatabaseProvider.future);
    for (final w in words) {
      await db.vocab.add(word: w, lemma: w);
    }
    report(
      'VOCABPERF ${words.length} saved words over pages 0–$lastPage '
      '(commonest: ${words.take(5).join(', ')})',
    );
    await settle(tester);
    final dictionary = await r.container.read(dictionaryProvider.future);
    report(
      'VOCABPERF dictionary ${dictionary == null ? 'NOT available (exact forms only)' : 'open'}',
    );

    final frames = <ui.FrameTiming>[];
    void collect(List<ui.FrameTiming> t) => frames.addAll(t);
    var checks = 0, withUnderlines = 0, dots = 0;
    binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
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
        checks++;
        final painters = find
            .byWidgetPredicate(
              (w) => w is CustomPaint && w.painter is UnderlinePainter,
            )
            .evaluate()
            .map((e) => (e.widget as CustomPaint).painter! as UnderlinePainter)
            .toList();
        if (painters.isNotEmpty) withUnderlines++;
        for (final p in painters) {
          dots += p.dots.length;
        }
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
      'VOCABPERF ${Platform.operatingSystem} scroll with $_saved saved words: ${frames.length} frames in '
      '${_duration.inSeconds} s; build p99 ${(build[(build.length * .99).floor()] / 1000).toStringAsFixed(1)} ms; '
      'worst ${worst.inMilliseconds} ms; underlines drawn in $withUnderlines of $checks samples '
      '(${(dots / (checks == 0 ? 1 : checks)).toStringAsFixed(0)} dots a sample)',
    );
    if (_saved > 0) expect(withUnderlines, greaterThan(checks ~/ 2));
    expect(frames.length, greaterThan(_duration.inSeconds * 30));
    expect(worst, lessThanOrEqualTo(const Duration(milliseconds: 32)));
    await closeReader(tester, r);
  }, skip: !kProfileMode);
}
