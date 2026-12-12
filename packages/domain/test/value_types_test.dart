import 'package:domain/domain.dart';
import 'package:test/test.dart';

/// Checks value semantics for one type: two separately built equal values are
/// `==` with equal hash codes, each [variants] entry (one field changed) is
/// not `==`, and `toString` names every field.
///
/// [make] must build a fresh instance on every call (no `const`), otherwise
/// identity would stand in for value equality.
void valueType<T extends Object>(
  String name,
  T Function() make,
  List<T> variants,
  String expectedToString,
) {
  group(name, () {
    test('equal fields give equal values and hash codes', () {
      final a = make();
      final b = make();
      expect(identical(a, b), isFalse, reason: 'make() must not be const');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('changing any single field breaks equality', () {
      for (final v in variants) {
        expect(v, isNot(make()), reason: '$v');
      }
    });

    test('toString names every field', () {
      expect(make().toString(), expectedToString);
    });
  });
}

const _a = Anchor(bookId: 'b', chapter: 1, offset: 2);
const _a2 = Anchor(bookId: 'b', chapter: 1, offset: 9);

/// A fresh (non-const) anchor in book `b`, chapter 1.
Anchor _anchor(int offset) => Anchor(bookId: 'b', chapter: 1, offset: offset);

Glyph _glyph({int codeUnit = 65, int offset = 0}) => Glyph(
  codeUnit: codeUnit,
  chapter: 0,
  offset: offset,
  box: Rect(left: 0, top: 0, right: 5, bottom: 10),
);

void main() {
  test('BookFormat lists every supported format', () {
    expect(BookFormat.values.map((f) => f.name), [
      'pdf',
      'epub',
      'mobi',
      'fb2',
      'xps',
      'cbz',
      'image',
      'txt',
      'unknown',
    ]);
  });

  valueType('Rect', () => Rect(left: 1, top: 2, right: 3, bottom: 4), const [
    Rect(left: 0, top: 2, right: 3, bottom: 4),
    Rect(left: 1, top: 0, right: 3, bottom: 4),
    Rect(left: 1, top: 2, right: 0, bottom: 4),
    Rect(left: 1, top: 2, right: 3, bottom: 0),
  ], 'Rect(left: 1.0, top: 2.0, right: 3.0, bottom: 4.0)');

  test('Rect width and height', () {
    const r = Rect(left: 1, top: 2, right: 4, bottom: 7);
    expect(r.width, 3);
    expect(r.height, 5);
  });

  DocInfo docInfo({
    BookFormat format = BookFormat.epub,
    bool reflowable = true,
    int chapterCount = 3,
    int pageCount = 0,
    bool hasTextLayer = true,
    String? title = 'T',
    String? author = 'A',
  }) => DocInfo(
    format: format,
    reflowable: reflowable,
    chapterCount: chapterCount,
    pageCount: pageCount,
    hasTextLayer: hasTextLayer,
    title: title,
    author: author,
  );
  valueType(
    'DocInfo',
    docInfo,
    [
      docInfo(format: BookFormat.pdf),
      docInfo(reflowable: false),
      docInfo(chapterCount: 4),
      docInfo(pageCount: 1),
      docInfo(hasTextLayer: false),
      docInfo(title: null),
      docInfo(author: 'B'),
    ],
    'DocInfo(format: BookFormat.epub, reflowable: true, chapterCount: 3, '
        'pageCount: 0, hasTextLayer: true, title: T, author: A)',
  );

  valueType(
    'LayoutParams',
    () => LayoutParams(
      pageWidthPt: 400,
      pageHeightPt: 600,
      fontSizePt: 12,
      userCss: 'p{}',
    ),
    const [
      LayoutParams(
        pageWidthPt: 401,
        pageHeightPt: 600,
        fontSizePt: 12,
        userCss: 'p{}',
      ),
      LayoutParams(
        pageWidthPt: 400,
        pageHeightPt: 601,
        fontSizePt: 12,
        userCss: 'p{}',
      ),
      LayoutParams(
        pageWidthPt: 400,
        pageHeightPt: 600,
        fontSizePt: 13,
        userCss: 'p{}',
      ),
      LayoutParams(pageWidthPt: 400, pageHeightPt: 600, fontSizePt: 12),
    ],
    'LayoutParams(pageWidthPt: 400.0, pageHeightPt: 600.0, fontSizePt: 12.0, '
        'userCss: p{})',
  );

  valueType('Location', () => Location(chapter: 2, pageInChapter: 5), const [
    Location(chapter: 3, pageInChapter: 5),
    Location(chapter: 2, pageInChapter: 6),
  ], 'Location(chapter: 2, pageInChapter: 5)');

  TileRequest tile({
    int page = 1,
    double scale = 2,
    int x = 0,
    int y = 512,
    int w = 800,
    int h = 512,
    bool invertText = false,
    int backgroundRgba = 0xFFFFFFFF,
  }) => TileRequest(
    page: page,
    scale: scale,
    x: x,
    y: y,
    w: w,
    h: h,
    invertText: invertText,
    backgroundRgba: backgroundRgba,
  );
  valueType(
    'TileRequest',
    tile,
    [
      tile(page: 2),
      tile(scale: 1.5),
      tile(x: 1),
      tile(y: 0),
      tile(w: 1),
      tile(h: 1),
      tile(invertText: true),
      tile(backgroundRgba: 0),
    ],
    'TileRequest(page: 1, scale: 2.0, x: 0, y: 512, w: 800, h: 512, '
        'invertText: false, backgroundRgba: 4294967295)',
  );

  valueType(
    'Glyph',
    () => Glyph(
      codeUnit: 65,
      chapter: 1,
      offset: 2,
      box: Rect(left: 0, top: 0, right: 5, bottom: 10),
    ),
    const [
      Glyph(
        codeUnit: 66,
        chapter: 1,
        offset: 2,
        box: Rect(left: 0, top: 0, right: 5, bottom: 10),
      ),
      Glyph(
        codeUnit: 65,
        chapter: 2,
        offset: 2,
        box: Rect(left: 0, top: 0, right: 5, bottom: 10),
      ),
      Glyph(
        codeUnit: 65,
        chapter: 1,
        offset: 3,
        box: Rect(left: 0, top: 0, right: 5, bottom: 10),
      ),
      Glyph(
        codeUnit: 65,
        chapter: 1,
        offset: 2,
        box: Rect(left: 0, top: 0, right: 5, bottom: 11),
      ),
    ],
    'Glyph(codeUnit: 65, chapter: 1, offset: 2, '
        'box: Rect(left: 0.0, top: 0.0, right: 5.0, bottom: 10.0))',
  );

  valueType(
    'PageText',
    () => PageText(
      glyphs: [_glyph(), _glyph(offset: 1)],
      imageBlocks: [Rect(left: 0, top: 20, right: 50, bottom: 80)],
    ),
    [
      PageText(
        glyphs: [_glyph(), _glyph(offset: 2)],
        imageBlocks: const [Rect(left: 0, top: 20, right: 50, bottom: 80)],
      ),
      PageText(
        glyphs: [_glyph()],
        imageBlocks: const [Rect(left: 0, top: 20, right: 50, bottom: 80)],
      ),
      PageText(
        glyphs: [_glyph(), _glyph(offset: 1)],
        imageBlocks: const [Rect(left: 0, top: 21, right: 50, bottom: 80)],
      ),
      PageText(glyphs: [_glyph(), _glyph(offset: 1)], imageBlocks: const []),
    ],
    'PageText(glyphs: 2, imageBlocks: 1)',
  );

  test('PageText cannot be changed through its lists or the lists passed '
      'in', () {
    const block = Rect(left: 0, top: 0, right: 1, bottom: 1);
    final glyphs = [_glyph()];
    final blocks = [block];
    final page = PageText(glyphs: glyphs, imageBlocks: blocks);
    glyphs.add(_glyph(offset: 1));
    blocks.add(block);
    expect(page.glyphs, hasLength(1));
    expect(page.imageBlocks, hasLength(1));
    expect(() => page.glyphs.add(_glyph()), throwsUnsupportedError);
    expect(
      () => page.imageBlocks.add(
        const Rect(left: 0, top: 0, right: 1, bottom: 1),
      ),
      throwsUnsupportedError,
    );
  });

  valueType(
    'OutlineItem',
    () => OutlineItem(level: 0, title: 'Chapter 1', target: _anchor(2)),
    const [
      OutlineItem(level: 1, title: 'Chapter 1', target: _a),
      OutlineItem(level: 0, title: 'Chapter 2', target: _a),
      OutlineItem(level: 0, title: 'Chapter 1', target: _a2),
    ],
    'OutlineItem(level: 0, title: Chapter 1, '
        'target: Anchor(bookId: b, chapter: 1, offset: 2))',
  );

  valueType(
    'SearchHit',
    () => SearchHit(chapter: 1, start: 10, end: 15),
    const [
      SearchHit(chapter: 2, start: 10, end: 15),
      SearchHit(chapter: 1, start: 11, end: 15),
      SearchHit(chapter: 1, start: 10, end: 16),
    ],
    'SearchHit(chapter: 1, start: 10, end: 15)',
  );

  valueType(
    'TextRange',
    () => TextRange(
      start: _anchor(2),
      end: _anchor(9),
      quote: 'q',
      prefix: 'p',
      suffix: 's',
    ),
    const [
      TextRange(start: _a2, end: _a2, quote: 'q', prefix: 'p', suffix: 's'),
      TextRange(start: _a, end: _a, quote: 'q', prefix: 'p', suffix: 's'),
      TextRange(start: _a, end: _a2, prefix: 'p', suffix: 's'),
      TextRange(start: _a, end: _a2, quote: 'q', suffix: 's'),
      TextRange(start: _a, end: _a2, quote: 'q', prefix: 'p'),
    ],
    'TextRange(start: Anchor(bookId: b, chapter: 1, offset: 2), '
        'end: Anchor(bookId: b, chapter: 1, offset: 9), '
        'quote: q, prefix: p, suffix: s)',
  );
}
