import 'package:boooookkkss/features/annotations/annotated_page.dart';
import 'package:boooookkkss/features/reader/paged_reader_view.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

AnnotationPainter? painterOn(WidgetTester tester, int page) {
  final f = find.byKey(ValueKey('ann-$page'));
  if (f.evaluate().isEmpty) return null;
  return tester.widget<CustomPaint>(f).painter! as AnnotationPainter;
}

Future<Annotation> addHighlight(
  WidgetTester tester,
  ReaderHarness h, {
  required int chapter,
  required int start,
  required int end,
  HighlightColor color = HighlightColor.yellow,
  AnnotationKind kind = AnnotationKind.highlight,
}) async {
  final a = await tester.runAsync(
    () => h.db.annotations.add(
      bookId: h.bookId,
      kind: kind,
      color: color,
      note: kind == AnnotationKind.note ? 'n' : null,
      range: TextRange(
        start: Anchor(bookId: h.bookId, chapter: chapter, offset: start),
        end: Anchor(bookId: h.bookId, chapter: chapter, offset: end),
        quote: 'a' * (end - start),
      ),
    ),
  );
  await h.settle(tester, rounds: 6);
  return a!;
}

void main() {
  // Fake page p: chapter p ~/ 4, offsets (p % 4) * 100 + i, glyph i at x 20–30, y 10 + 5i (5 pt lines).
  testWidgets('a stored highlight is painted on its page, in scroll and paged '
      'mode, and goes when deleted', (tester) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    expect(painterOn(tester, 0), isNull);

    // Chapter 0, offsets 3..6 → page 0, glyphs 3, 4, 5 (one rect per 5-pt "line").
    final a = await addHighlight(
      tester,
      h,
      chapter: 0,
      start: 3,
      end: 6,
      color: HighlightColor.green,
    );
    final p = painterOn(tester, 0)!;
    final rects = p.painted[a.id]!;
    expect(rects, hasLength(3));
    // Cropped at contentTop 10: glyph 3 spans y 25–30 on the page → 15–20.
    expect(rects.first.top, closeTo(15, 0.01));
    expect(rects.first.left, closeTo(20, 0.01));
    expect(
      p.ranges.single.fill,
      ReaderHighlights.fill(ReaderThemes.ink, 'green'),
    );
    expect(p.ranges.single.marker, isNull);
    expect(painterOn(tester, 1), isNull);

    await h.resolve(
      tester,
      h.controller.setPrefs(h.state!.prefs.copyWith(mode: ReadingMode.paged)),
    );
    await h.settle(tester, rounds: 6);
    expect(find.byType(PagedReaderView), findsOneWidget);
    expect(painterOn(tester, 0)!.painted[a.id]!.first.top, closeTo(25, 0.01));

    await tester.runAsync(() => h.db.annotations.delete(a.id));
    await h.settle(tester, rounds: 6);
    expect(painterOn(tester, 0), isNull);
  });

  testWidgets('a note gets a marker; a range crossing chapters is painted on '
      'both sides', (tester) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    final note = await addHighlight(
      tester,
      h,
      chapter: 0,
      start: 10,
      end: 12,
      kind: AnnotationKind.note,
      color: HighlightColor.pink,
    );
    expect(
      painterOn(tester, 0)!.ranges.single.marker,
      ReaderHighlights.swatch(ReaderThemes.ink, 'pink'),
    );
    await tester.runAsync(() => h.db.annotations.delete(note.id));

    // Chapter 0 offset 398 (page 3, last glyphs) → chapter 1 offset 2 (page 4).
    final a = await tester.runAsync(
      () => h.db.annotations.add(
        bookId: h.bookId,
        kind: AnnotationKind.highlight,
        range: TextRange(
          start: Anchor(bookId: h.bookId, chapter: 0, offset: 398),
          end: Anchor(bookId: h.bookId, chapter: 1, offset: 2),
        ),
      ),
    );
    h.controller.goTo(Anchor(bookId: h.bookId, chapter: 0, offset: 390));
    await h.settle(tester, rounds: 10);
    expect(painterOn(tester, 3)!.painted[a!.id], hasLength(2));
    expect(painterOn(tester, 4)!.painted[a.id], hasLength(2));
  });

  testWidgets('a note crossing pages gets its marker on the last page only', (
    tester,
  ) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    h.controller.goTo(Anchor(bookId: h.bookId, chapter: 1, offset: 80));
    await h.settle(tester, rounds: 8);
    // Chapter 1 offsets 90..110: page 4 holds 90–99, page 5 holds 100–109.
    final note = await addHighlight(
      tester,
      h,
      chapter: 1,
      start: 90,
      end: 110,
      kind: AnnotationKind.note,
    );
    final on4 = painterOn(
      tester,
      4,
    )!.ranges.singleWhere((r) => r.id == note.id);
    final on5 = painterOn(
      tester,
      5,
    )!.ranges.singleWhere((r) => r.id == note.id);
    expect(on4.marker, isNull);
    expect(on5.marker, isNotNull);
  });

  testWidgets('fixed layout (PDF) pages are painted at their scale', (
    tester,
  ) async {
    final doc = FakeBookDocument(
      format: BookFormat.pdf,
      chapters: 3,
      pagesPerChapter: 1,
      contentTop: 10,
      contentBottom: 510,
    );
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    final a = await addHighlight(tester, h, chapter: 0, start: 0, end: 1);
    // Page 400 pt wide in a 400 px viewport → scale 1, not cropped.
    expect(painterOn(tester, 0)!.painted[a.id]!.single.top, closeTo(10, 0.01));
  });
}
