import 'dart:math';
import 'dart:typed_data';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

PageExtent _p(int first, double top, double bottom) =>
    PageExtent(firstOffset: first, contentTop: top, contentBottom: bottom);

void main() {
  group('ReaderPrefs', () {
    test(
      'defaults: scroll, Ink (Paper/Ink toggle), Literata 20 pt, fit width',
      () {
        const d = ReaderPrefs.defaults;
        expect(d.mode, ReadingMode.scroll);
        expect(
          (d.themeId, d.lightThemeId, d.darkThemeId),
          ('ink', 'paper', 'ink'),
        );
        expect(d.fontId, 'literata');
        expect((d.sizePt, d.lineHeight, d.marginPt), (20.0, 1.6, 28.0));
        expect(d.fit, FixedFit.width);
      },
    );

    test('JSON round trip', () {
      final p = ReaderPrefs.defaults.copyWith(
        mode: ReadingMode.paged,
        themeId: 'sepia',
        lightThemeId: 'sepia',
        darkThemeId: 'oled',
        fontId: 'lora',
        sizePt: 17.5,
        lineHeight: 1.4,
        marginPt: 12,
        fit: FixedFit.page,
      );
      expect(ReaderPrefs.fromJson(p.toJson()), p);
      expect(p, isNot(ReaderPrefs.defaults));
    });

    test('missing, unknown or mistyped keys fall back to the defaults', () {
      expect(ReaderPrefs.fromJson(const {}), ReaderPrefs.defaults);
      final p = ReaderPrefs.fromJson(const {
        'mode': 'sideways',
        'sizePt': 'big',
        'font': 7,
        'lineHeight': 2,
        'extra': true,
      });
      expect(p.mode, ReadingMode.scroll);
      expect(p.sizePt, 20);
      expect(p.fontId, 'literata');
      expect(p.lineHeight, 2.0); // an int is a fine number
    });

    test('copyWith with no arguments is equal', () {
      expect(ReaderPrefs.defaults.copyWith(), ReaderPrefs.defaults);
      expect(
        ReaderPrefs.defaults.copyWith().hashCode,
        ReaderPrefs.defaults.hashCode,
      );
    });
  });

  group('ChapterPages', () {
    // A blank first page (P&P page 0), two text pages, a blank last page.
    final pages = ChapterPages(
      chapter: 3,
      firstPage: 10,
      pages: [_p(0, 0, 0), _p(0, 20, 600), _p(1500, 0, 520.5), _p(2600, 0, 0)],
    );

    test('contentHeight is the sum of cropped heights', () {
      expect(pages.contentHeight, closeTo(580 + 520.5, 1e-9));
      expect(pages.pages[1].height, 580);
      expect(pages.pages[0].height, 0);
    });

    test('pageForOffset finds the page that holds the offset', () {
      expect(pages.pageForOffset(0), 11); // not the blank page before it
      expect(pages.pageForOffset(1499), 11);
      expect(pages.pageForOffset(1500), 12);
      expect(pages.pageForOffset(2599), 12);
      expect(
        pages.pageForOffset(-5),
        11,
      ); // before any text: the first page with text
      expect(
        pages.pageForOffset(2600),
        12,
      ); // the chapter end: last page with text
      expect(pages.pageForOffset(99999), 12);
      expect(pages.lastPage, 13);
    });

    test('pageForOffset matches a linear scan (property)', () {
      final r = Random(3);
      for (var i = 0; i < 200; i++) {
        var offset = 0;
        final list = <PageExtent>[];
        for (var k = 0; k < 1 + r.nextInt(12); k++) {
          final empty = r.nextInt(5) == 0;
          list.add(_p(offset, 0, empty ? 0 : 100));
          if (!empty) offset += 1 + r.nextInt(400);
        }
        final cp = ChapterPages(chapter: 0, firstPage: 5, pages: list);
        for (var o = -1; o <= offset + 1; o += 1 + r.nextInt(30)) {
          var want = -1;
          for (var k = 0; k < list.length; k++) {
            if (list[k].height > 0 && list[k].firstOffset <= o) want = k;
          }
          if (want < 0) {
            want = list.indexWhere((p) => p.height > 0);
            if (want < 0) want = 0;
          }
          expect(cp.pageForOffset(o), 5 + want, reason: 'offset $o in $list');
        }
      }
    });

    test('encode/decode round trip', () {
      final back = ChapterPages.decode(pages.encode());
      expect(back, pages);
      expect(back.hashCode, pages.hashCode);
    });

    test('decode rejects other versions and truncated blobs', () {
      final bytes = pages.encode();
      expect(
        () => ChapterPages.decode(Uint8List.fromList([99, ...bytes.skip(1)])),
        throwsFormatException,
      );
      expect(
        () => ChapterPages.decode(
          Uint8List.sublistView(bytes, 0, bytes.length - 1),
        ),
        throwsFormatException,
      );
      expect(() => ChapterPages.decode(Uint8List(0)), throwsFormatException);
    });

    test('rejects an empty page list and offsets that go backwards', () {
      expect(
        () => ChapterPages(chapter: 0, firstPage: 0, pages: const []),
        throwsArgumentError,
      );
      expect(
        () => ChapterPages(
          chapter: 0,
          firstPage: 0,
          pages: [_p(10, 0, 1), _p(5, 0, 1)],
        ),
        throwsArgumentError,
      );
      expect(() => _p(0, 10, 5), throwsArgumentError);
    });
  });

  test('Book and BookProgress are value types', () {
    final at = DateTime.utc(2026, 12, 14);
    Book book() => Book(
      id: 'b',
      partialHash: 'h',
      format: BookFormat.epub,
      addedAt: at,
      title: 'T',
    );
    expect(book(), book());
    expect(book().hashCode, book().hashCode);
    const a = Anchor(bookId: 'b', chapter: 1, offset: 2);
    expect(
      BookProgress(anchor: a, percent: 0.5, updatedAt: at),
      BookProgress(anchor: a, percent: 0.5, updatedAt: at),
    );
  });
}
