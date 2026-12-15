import '../dictionary/vocab_underlines.dart' show VocabUnderline;

import 'dart:ui' as ui;

import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A text selection in the reader: [start] inclusive, [end] exclusive, `start < end`. [annotationId] is set when the
/// selection is an existing highlight that was tapped. [touch] when it was made by touch (handles are shown).
final class ReaderSelection {
  const ReaderSelection({
    required this.start,
    required this.end,
    this.annotationId,
    this.touch = false,
  });

  /// The selection between two carets, in either order; null when they are the same.
  static ReaderSelection? between(Anchor a, Anchor b, {bool touch = false}) {
    final c = a.compareTo(b);
    if (c == 0) return null;
    return c < 0
        ? ReaderSelection(start: a, end: b, touch: touch)
        : ReaderSelection(start: b, end: a, touch: touch);
  }

  final Anchor start;
  final Anchor end;
  final String? annotationId;
  final bool touch;

  bool touchesChapter(int chapter) =>
      start.chapter <= chapter && chapter <= end.chapter;

  @override
  bool operator ==(Object other) =>
      other is ReaderSelection &&
      other.start == start &&
      other.end == end &&
      other.annotationId == annotationId &&
      other.touch == touch;

  @override
  int get hashCode => Object.hash(start, end, annotationId, touch);

  @override
  String toString() =>
      'ReaderSelection(${start.chapter}:${start.offset}-${end.chapter}:${end.offset}'
      '${annotationId == null ? '' : ' of $annotationId'})';
}

/// The reader's current selection, per book.
final readerSelectionProvider = NotifierProvider.autoDispose
    .family<ReaderSelectionNotifier, ReaderSelection?, String>(
      ReaderSelectionNotifier.new,
    );

class ReaderSelectionNotifier extends Notifier<ReaderSelection?> {
  ReaderSelectionNotifier(this.bookId);

  final String bookId;

  @override
  ReaderSelection? build() => null;

  void set(ReaderSelection? selection) => state = selection;
  void clear() => state = null;
}

bool _hasBox(Glyph g) => g.box.right > g.box.left && g.box.bottom > g.box.top;

double _verticalGap(Glyph g, double y) => y < g.box.top
    ? g.box.top - y
    : y > g.box.bottom
    ? y - g.box.bottom
    : 0;

/// The glyph of [text] nearest to [p] (page points): on the nearest line, then the nearest along it.
int? nearestGlyph(PageText text, ui.Offset p) {
  final glyphs = text.glyphs;
  int? lineGlyph;
  var bestGap = double.infinity;
  for (var i = 0; i < glyphs.length; i++) {
    final g = glyphs[i];
    if (!_hasBox(g)) continue;
    final gap = _verticalGap(g, p.dy);
    if (gap < bestGap) {
      bestGap = gap;
      lineGlyph = i;
      if (gap == 0) break;
    }
  }
  if (lineGlyph == null) return null;
  final line = glyphs[lineGlyph].box;
  int? best;
  var bestDx = double.infinity;
  for (var i = 0; i < glyphs.length; i++) {
    final g = glyphs[i];
    if (!_hasBox(g)) continue;
    final overlap =
        (g.box.bottom < line.bottom ? g.box.bottom : line.bottom) -
        (g.box.top > line.top ? g.box.top : line.top);
    final minH = (g.box.bottom - g.box.top) < (line.bottom - line.top)
        ? g.box.bottom - g.box.top
        : line.bottom - line.top;
    if (overlap <= minH * 0.5) continue;
    final dx = p.dx < g.box.left
        ? g.box.left - p.dx
        : p.dx > g.box.right
        ? p.dx - g.box.right
        : 0.0;
    if (dx < bestDx) {
      bestDx = dx;
      best = i;
      if (dx == 0) break;
    }
  }
  return best;
}

/// The caret at [p] (page points): before the nearest glyph when [p] is left of its centre, else after it.
Anchor? caretAt(PageText text, ui.Offset p, String bookId) {
  final i = nearestGlyph(text, p);
  if (i == null) return null;
  final g = text.glyphs[i];
  final after = p.dx >= (g.box.left + g.box.right) / 2;
  return Anchor(
    bookId: bookId,
    chapter: g.chapter,
    offset: after ? g.offset + 1 : g.offset,
  );
}

/// The longest selection the toolbar's Look up accepts, in letters.
const maxLookupLetters = 40;

final _letter = RegExp(r'\p{L}', unicode: true);

final _wordChar = RegExp(r"[\p{L}\p{N}\p{M}'’_-]", unicode: true);

bool _isWordUnit(int unit) =>
    (unit >= 0xD800 && unit <= 0xDFFF) ||
    _wordChar.hasMatch(String.fromCharCode(unit));

/// The word under [p] (page points): the run of word characters around the nearest glyph, within its chapter and
/// this page. A glyph that is not a word character selects itself.
({Anchor start, Anchor end})? wordAt(
  PageText text,
  ui.Offset p,
  String bookId,
) {
  final i = nearestGlyph(text, p);
  if (i == null) return null;
  final glyphs = text.glyphs;
  final g = glyphs[i];
  var first = i, last = i;
  if (_isWordUnit(g.codeUnit)) {
    while (first > 0 &&
        glyphs[first - 1].chapter == g.chapter &&
        glyphs[first - 1].offset == glyphs[first].offset - 1 &&
        _isWordUnit(glyphs[first - 1].codeUnit)) {
      first--;
    }
    while (last + 1 < glyphs.length &&
        glyphs[last + 1].chapter == g.chapter &&
        glyphs[last + 1].offset == glyphs[last].offset + 1 &&
        _isWordUnit(glyphs[last + 1].codeUnit)) {
      last++;
    }
  }
  return (
    start: Anchor(
      bookId: bookId,
      chapter: g.chapter,
      offset: glyphs[first].offset,
    ),
    end: Anchor(
      bookId: bookId,
      chapter: g.chapter,
      offset: glyphs[last].offset + 1,
    ),
  );
}

/// What a page on screen offers the selection gestures (implemented by the annotated page).
abstract interface class RegisteredPage {
  int get page;

  /// The page's box on screen; null when not laid out.
  ui.Rect? get globalRect;

  /// Page points of a global position.
  ui.Offset toPage(ui.Offset global);

  /// A global position of page points.
  ui.Offset toGlobal(ui.Offset pagePoint);

  /// Its page text once loaded.
  PageText? get text;

  /// Starts loading the page text (a pointer is about to select on it).
  void prefetch();

  /// The annotations drawn on it.
  List<Annotation> get annotations;

  /// The saved words underlined on it.
  List<VocabUnderline> get underlines;
}

/// The pages currently built by the reading view, for mapping pointers to text and text to the screen.
final class PageRegistry {
  final _pages = <int, RegisteredPage>{};

  void add(RegisteredPage p) => _pages[p.page] = p;

  void remove(RegisteredPage p) {
    if (identical(_pages[p.page], p)) _pages.remove(p.page);
  }

  Iterable<RegisteredPage> get pages => _pages.values;

  /// The page under [global], or the nearest one on screen.
  RegisteredPage? pageAt(ui.Offset global) {
    RegisteredPage? best;
    var bestD = double.infinity;
    for (final p in _pages.values) {
      final r = p.globalRect;
      if (r == null) continue;
      if (r.contains(global)) return p;
      final dx = global.dx < r.left
          ? r.left - global.dx
          : global.dx > r.right
          ? global.dx - r.right
          : 0.0;
      final dy = global.dy < r.top
          ? r.top - global.dy
          : global.dy > r.bottom
          ? global.dy - r.bottom
          : 0.0;
      final d = dx * dx + dy * dy;
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    return best;
  }

  /// Starts loading the text of the page under [global].
  void prefetch(ui.Offset global) => pageAt(global)?.prefetch();

  Anchor? caretAtGlobal(ui.Offset global, String bookId) {
    final p = pageAt(global);
    p?.prefetch();
    final text = p?.text;
    if (p == null || text == null) return null;
    return caretAt(text, p.toPage(global), bookId);
  }

  ({Anchor start, Anchor end})? wordAtGlobal(ui.Offset global, String bookId) {
    final p = pageAt(global);
    p?.prefetch();
    final text = p?.text;
    if (p == null || text == null) return null;
    return wordAt(text, p.toPage(global), bookId);
  }

  /// The underlined saved word under [global], if any, as its range.
  ({Anchor start, Anchor end})? underlineAtGlobal(
    ui.Offset global,
    String bookId,
  ) {
    final p = pageAt(global);
    if (p == null || !(p.globalRect?.contains(global) ?? false)) return null;
    final at = p.toPage(global);
    for (final u in p.underlines) {
      for (final r in u.rects) {
        if (r.inflate(1).contains(at)) {
          return (
            start: Anchor(bookId: bookId, chapter: u.chapter, offset: u.start),
            end: Anchor(bookId: bookId, chapter: u.chapter, offset: u.end),
          );
        }
      }
    }
    return null;
  }

  /// The highlight or note drawn under [global], if any.
  Annotation? annotationAtGlobal(ui.Offset global) {
    final p = pageAt(global);
    final text = p?.text;
    if (p == null ||
        text == null ||
        !(p.globalRect?.contains(global) ?? false)) {
      return null;
    }
    final at = p.toPage(global);
    for (final g in text.glyphs) {
      if (!_hasBox(g)) continue;
      final box = ui.Rect.fromLTRB(
        g.box.left,
        g.box.top,
        g.box.right,
        g.box.bottom,
      );
      if (!box.inflate(1).contains(at)) continue;
      for (final a in p.annotations) {
        if (a.kind != AnnotationKind.bookmark &&
            a.covers(g.chapter, g.offset)) {
          return a;
        }
      }
    }
    return null;
  }

  /// The text of [start, end) when it is one word of at most [maxLookupLetters] letters (word characters only, no
  /// gaps), read from the pages on screen; null for anything else.
  String? singleWord(Anchor start, Anchor end) {
    if (start.chapter != end.chapter) return null;
    final length = end.offset - start.offset;
    if (length <= 0 || length > maxLookupLetters) return null;
    final units = <int, int>{};
    for (final p in _pages.values) {
      final text = p.text;
      if (text == null) continue;
      for (final g in text.glyphs) {
        if (g.chapter == start.chapter &&
            g.offset >= start.offset &&
            g.offset < end.offset) {
          units[g.offset] = g.codeUnit;
        }
      }
    }
    final buffer = StringBuffer();
    var letters = 0;
    for (var o = start.offset; o < end.offset; o++) {
      final u = units[o];
      if (u == null || !_isWordUnit(u)) return null;
      if (_letter.hasMatch(String.fromCharCode(u))) letters++;
      buffer.writeCharCode(u);
    }
    return letters == 0 ? null : buffer.toString();
  }

  /// Global boxes of the glyphs in [start, end) on the pages on screen, in reading order.
  List<ui.Rect> globalBoxes(Anchor start, Anchor end) {
    final out = <ui.Rect>[];
    final pages = _pages.values.toList()..sort((a, b) => a.page - b.page);
    for (final p in pages) {
      final text = p.text;
      if (text == null) continue;
      for (final g in text.glyphs) {
        if (!_hasBox(g)) continue;
        final at = Anchor(
          bookId: start.bookId,
          chapter: g.chapter,
          offset: g.offset,
        );
        if (at.compareTo(start) < 0 || at.compareTo(end) >= 0) continue;
        out.add(
          ui.Rect.fromPoints(
            p.toGlobal(ui.Offset(g.box.left, g.box.top)),
            p.toGlobal(ui.Offset(g.box.right, g.box.bottom)),
          ),
        );
      }
    }
    return out;
  }
}
