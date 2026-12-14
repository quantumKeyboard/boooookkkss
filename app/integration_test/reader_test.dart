// The reader end to end (T317), on Windows and on the Android emulator:
//   flutter test integration_test/reader_test.dart -d windows
//   flutter test integration_test/reader_test.dart -d emulator-5554
// On Windows the books are the repo's fixtures (P&P, text-outline.pdf); on Android (no repo on the device) they are
// generated (integration_test/support/books.dart). `--dart-define=BK_GENERATED=true` uses the generated books on Windows too.
import 'dart:io';
import 'dart:math' as math;

import 'package:boooookkkss/features/reader/hit_highlight.dart';
import 'package:boooookkkss/features/reader/paged_reader_view.dart';
import 'package:boooookkkss/features/reader/reader_style.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/features/reader/toc_sheet.dart';
import 'package:boooookkkss/main.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';

final _os = Platform.operatingSystem;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('EPUB: read, search, contents, settings, paged, reopen', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('bk_reader_');
    final path = testBook(dir, epub: true);
    final expect_ = expectationsFor(path);
    report('BOOK $path');
    await pumpApp(tester, dir, () => path);

    final opened = await openAndTime(
      tester,
      find.byKey(HomeScreen.openBookButtonKey),
    );
    report(
      'TIMING $_os epub first open: first page ${opened.firstPageMs} ms, '
      'first tile ${opened.firstTileMs} ms',
    );
    final r = opened.reader;
    await settle(tester);

    // Page text: the page at the top has glyphs, and the chapter's text is there.
    final top = await _topGlyphs(r);
    expect(top.glyphs, isNotEmpty);
    final textChapter =
        top.glyphs.first.chapter; // the cover chapter has no text
    final chapterText = await r.state.doc.chapterTextRange(
      textChapter,
      0,
      math.min(200, await r.state.doc.chapterLength(textChapter)),
    );
    expect(chapterText.trim(), isNotEmpty);

    // Search: a hit jumps to the top and is painted.
    final hits = await r.controller.search(expect_.word);
    report('SEARCH "${expect_.word}": ${hits.length} hits');
    expect(hits, isNotEmpty);
    final hit = hits[hits.length ~/ 2];
    r.controller.goToHit(hit);
    await settle(tester);
    expect(
      (r.state.position.chapter, r.state.position.offset),
      (hit.chapter, hit.start),
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is HitPainter,
      ),
      findsWidgets,
    );

    // Contents, through the sheet: an entry puts its anchor at the top.
    final items = await r.controller.outline();
    expect(items.length, greaterThanOrEqualTo(expect_.tocAtLeast));
    await tester.tapAt(tester.getCenter(find.byType(ScrollReaderView)));
    await settle(tester, frames: 6);
    await tester.tap(find.byKey(const Key('sheet.contents')));
    await pumpUntil(
      tester,
      () => find.byType(TocSheet).evaluate().isNotEmpty,
      what: 'the contents',
    );
    await settle(tester, frames: 6);
    final entry = find.byKey(const Key('toc.2'));
    await tester.scrollUntilVisible(
      entry,
      -100,
      scrollable: find
          .descendant(
            of: find.byType(TocSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(entry);
    await settle(tester);
    expect(r.state.position, items[2].target);

    // Settings change what is drawn (F-RDR-03) and keep the text at the top (F-RDR-05).
    Future<void> apply(ReaderPrefs prefs) async {
      await r.controller.setPrefs(prefs);
      await settle(tester);
    }

    final anchor = r.state.position;
    final base = await _topGlyphs(r);
    await apply(r.state.prefs.copyWith(fontId: 'lora'));
    final lora = await _topGlyphs(r);
    expect(lora.anchorBox.width, isNot(closeTo(base.anchorBox.width, 0.01)));
    await apply(r.state.prefs.copyWith(sizePt: 26));
    final big = await _topGlyphs(r);
    expect(big.anchorBox.height, greaterThan(lora.anchorBox.height * 1.15));
    expect(r.state.position, anchor, reason: 'the same text stays at the top');
    await apply(r.state.prefs.copyWith(lineHeight: 1.9));
    final airy = await _topGlyphs(r);
    expect(airy.linePitch, greaterThan(big.linePitch * 1.1));
    // The text moves by exactly the change in margin (the page's own CSS indents are the same in both).
    final lefts = <double>[], wants = <double>[];
    for (final margin in [16.0, 44.0]) {
      await apply(r.state.prefs.copyWith(marginPt: margin));
      lefts.add((await _topGlyphs(r)).left);
      wants.add(r.state.prefs.marginAt(r.state.layout!.viewport.width));
    }
    report('MARGINS want $wants, leftmost glyph $lefts');
    expect(lefts[1] - lefts[0], closeTo(wants[1] - wants[0], 1));
    expect(lefts[0], greaterThanOrEqualTo(wants[0] - 1));
    if (isGenerated(path)) {
      // No publisher CSS: the text starts exactly at the margin.
      expect(lefts[0], closeTo(wants[0], 1));
    }
    for (final theme in ['paper', 'sepia', 'ink']) {
      await apply(r.state.prefs.copyWith(themeId: theme));
      final px = await pixelsOf(tester, find.byType(ScrollReaderView));
      final bg = ReaderThemes.byId(theme).background;
      expect(
        px(4, 4),
        [bg.r, bg.g, bg.b].map((c) => (c * 255).round()).toList(),
        reason: '$theme background',
      );
    }
    expect(r.state.position, anchor);

    // Paged and back keeps the position.
    await apply(r.state.prefs.copyWith(mode: ReadingMode.paged));
    expect(find.byType(PagedReaderView), findsOneWidget);
    expect(r.state.position, anchor);
    await apply(r.state.prefs.copyWith(mode: ReadingMode.scroll));
    expect(find.byType(ScrollReaderView), findsOneWidget);
    expect(r.state.position, anchor);

    // Scroll on, close, reopen from the recent books (by its stored path): the exact anchor comes back.
    await tester.drag(find.byType(ScrollReaderView), const Offset(0, -500));
    await settle(tester, frames: 40); // > the 1 s save delay
    final saved = r.state.position;
    final prefs = r.state.prefs;
    expect(saved, isNot(anchor));
    await closeReader(tester, r);
    await settle(tester, frames: 10);
    expect(find.byType(ScrollReaderView), findsNothing);
    final reopened = await openAndTime(
      tester,
      find.byKey(HomeScreen.recentBookKey(r.bookId)),
    );
    report(
      'TIMING $_os epub reopen (cached layout): first page ${reopened.firstPageMs} ms, '
      'first tile ${reopened.firstTileMs} ms',
    );
    await settle(tester);
    expect(reopened.reader.state.position, saved);
    // The settings were saved for this book: the reopened reader lays out with them.
    expect(reopened.reader.state.prefs, prefs);
  });

  testWidgets('PDF: read, search, paged, reopen', (tester) async {
    final dir = Directory.systemTemp.createTempSync('bk_reader_pdf_');
    final path = testBook(dir, epub: false);
    final word = isGenerated(path) ? 'HELLO' : 'Lighthouse';
    await pumpApp(tester, dir, () => path);
    final opened = await openAndTime(
      tester,
      find.byKey(HomeScreen.openBookButtonKey),
    );
    report(
      'TIMING $_os pdf first open: first page ${opened.firstPageMs} ms, '
      'first tile ${opened.firstTileMs} ms',
    );
    final r = opened.reader;
    await settle(tester);
    expect(r.state.info.reflowable, isFalse);
    expect((await r.state.doc.pageText(0)).glyphs, isNotEmpty);

    final hits = await r.controller.search(word);
    expect(hits, isNotEmpty);
    r.controller.goToHit(hits.last);
    await settle(tester);
    expect(r.state.position.chapter, hits.last.chapter);

    await r.controller.setPrefs(
      r.state.prefs.copyWith(mode: ReadingMode.paged),
    );
    await settle(tester);
    expect(find.byType(PagedReaderView), findsOneWidget);
    await r.controller.setPrefs(
      r.state.prefs.copyWith(mode: ReadingMode.scroll),
    );
    await settle(tester, frames: 40);
    final saved = r.state.position;

    await closeReader(tester, r);
    await settle(tester, frames: 10);
    final again = await openAndTime(
      tester,
      find.byKey(HomeScreen.recentBookKey(r.bookId)),
    );
    await settle(tester);
    expect(again.reader.state.position, saved);
  });
}

/// The glyphs of the page at the top: the anchor's glyph box, the leftmost glyph edge (the margin) and the
/// typical distance between lines.
Future<({List<Glyph> glyphs, Rect anchorBox, double left, double linePitch})>
_topGlyphs(OpenReader r) async {
  final s = r.state;
  final at = await s.layout!.geometry.locate(s.position);
  // The first page from the top that draws text (a cover page has none).
  var drawn = <Glyph>[];
  for (var p = at.page; drawn.isEmpty && p < s.layout!.pageCount; p++) {
    drawn = [
      for (final g in (await s.doc.pageText(p)).glyphs)
        if (g.box.right > g.box.left) g,
    ];
  }
  final anchor = drawn.firstWhere(
    (g) => g.chapter == s.position.chapter && g.offset >= s.position.offset,
    orElse: () => drawn.first,
  );
  final tops = <double>{
    for (final g in drawn) g.box.top.roundToDouble(),
  }.toList()..sort();
  final gaps = [
    for (var i = 1; i < tops.length; i++)
      if (tops[i] - tops[i - 1] > 2) tops[i] - tops[i - 1],
  ]..sort();
  return (
    glyphs: drawn,
    anchorBox: anchor.box,
    left: drawn.map((g) => g.box.left).reduce(math.min),
    linePitch: gaps.isEmpty ? 0.0 : gaps[gaps.length ~/ 2],
  );
}
