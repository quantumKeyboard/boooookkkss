import 'anchor.dart';
import 'text_range.dart';

/// What an annotation is. Stored by [Enum.name].
enum AnnotationKind { highlight, note, bookmark }

/// The colour of a highlight or note. Stored by [Enum.name]; design_system maps each to paint per reader theme.
enum HighlightColor { yellow, green, blue, pink, purple }

/// Code units of context kept before and after a range.
const contextLength = 32;

/// The longest quote stored for a range (longer ranges keep only their start).
const maxQuoteLength = 1000;

/// Code units after a point (bookmark) kept as its quote.
const pointQuoteLength = 64;

/// A highlight, a note (a highlight with text) or a bookmark (a point), anchored to chapter text (ADR 0004).
final class Annotation {
  const Annotation({
    required this.id,
    required this.bookId,
    required this.kind,
    required this.range,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
    this.note,
  });

  final String id;
  final String bookId;
  final AnnotationKind kind;

  /// `start` inclusive, `end` exclusive. A bookmark has `start == end`.
  final TextRange range;

  /// Unused for bookmarks.
  final HighlightColor color;

  /// The note's text ([AnnotationKind.note] only).
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isPoint => range.start == range.end;

  /// Whether the character at ([chapter], [offset]) lies inside the range.
  bool covers(int chapter, int offset) {
    final s = range.start, e = range.end;
    final afterStart =
        chapter > s.chapter || (chapter == s.chapter && offset >= s.offset);
    final beforeEnd =
        chapter < e.chapter || (chapter == e.chapter && offset < e.offset);
    return afterStart && beforeEnd;
  }

  /// Whether the range starts, ends or passes through [chapter].
  bool touchesChapter(int chapter) =>
      range.start.chapter <= chapter && chapter <= range.end.chapter;

  Annotation copyWith({
    AnnotationKind? kind,
    TextRange? range,
    HighlightColor? color,
    String? note,
    bool clearNote = false,
    DateTime? updatedAt,
  }) => Annotation(
    id: id,
    bookId: bookId,
    kind: kind ?? this.kind,
    range: range ?? this.range,
    color: color ?? this.color,
    note: clearNote ? null : (note ?? this.note),
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  @override
  bool operator ==(Object other) =>
      other is Annotation &&
      other.id == id &&
      other.bookId == bookId &&
      other.kind == kind &&
      other.range == range &&
      other.color == color &&
      other.note == note &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode =>
      Object.hash(id, bookId, kind, range, color, note, createdAt, updatedAt);

  @override
  String toString() =>
      'Annotation($id, ${kind.name}, ${range.start.chapter}:${range.start.offset}'
      '-${range.end.chapter}:${range.end.offset}, ${color.name})';
}

bool _isHigh(int unit) => unit >= 0xD800 && unit <= 0xDBFF;
bool _isLow(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

/// [i] moved off the middle of a surrogate pair (towards [towardsStart] or the end).
int _safe(String t, int i, {required bool towardsStart}) {
  if (i <= 0 || i >= t.length) return i.clamp(0, t.length);
  if (_isLow(t.codeUnitAt(i)) && _isHigh(t.codeUnitAt(i - 1))) {
    return towardsStart ? i - 1 : i + 1;
  }
  return i;
}

/// The range [start, end) of [chapterText] (one chapter) with its quote, prefix and suffix (ADR 0004).
/// A point (`start == end`, a bookmark) quotes the [pointQuoteLength] units after it.
TextRange rangeWithContext({
  required String bookId,
  required int chapter,
  required int start,
  required int end,
  required String chapterText,
}) {
  final t = chapterText;
  final s = start.clamp(0, t.length), e = end.clamp(s, t.length);
  final quoteEnd = _safe(
    t,
    s == e
        ? s + pointQuoteLength
        : (e - s > maxQuoteLength ? s + maxQuoteLength : e),
    towardsStart: true,
  );
  final prefixStart = _safe(t, s - contextLength, towardsStart: false);
  final suffixEnd = _safe(t, e + contextLength, towardsStart: true);
  return TextRange(
    start: Anchor(bookId: bookId, chapter: chapter, offset: s),
    end: Anchor(bookId: bookId, chapter: chapter, offset: e),
    quote: t.substring(s, quoteEnd.clamp(s, t.length)),
    prefix: t.substring(prefixStart, s),
    suffix: t.substring(e, suffixEnd),
  );
}

/// Whitespace as libreader counts it (`lr_text_is_space`): never content in chapter text.
bool isTextSpace(int c) =>
    c <= 0x20 ||
    (c >= 0x7F && c <= 0xA0) ||
    c == 0x1680 ||
    (c >= 0x2000 && c <= 0x200B) ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x202F ||
    c == 0x205F ||
    c == 0x3000 ||
    c == 0xFEFF;

/// [s] without whitespace, and for each kept unit its index in [s].
({String text, List<int> map}) _squeeze(String s) {
  final units = <int>[], map = <int>[];
  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    if (isTextSpace(c)) continue;
    units.add(c);
    map.add(i);
  }
  return (text: String.fromCharCodes(units), map: map);
}

String _squeezed(String s) => _squeeze(s).text;

/// Whether [textAtRange] (the chapter text now at the range's offsets) is the range's quote, whitespace aside.
bool quoteMatches(TextRange range, String textAtRange) {
  final q = range.quote;
  if (q == null) return false;
  return _squeezed(q) == _squeezed(textAtRange);
}

/// Quotes shorter than this (whitespace aside) move only when the new place agrees with some of their stored context.
const _minQuoteWithoutContext = 16;

/// Where [range]'s quote now sits in [chapterText] (the text of [chapter]); null when it is not there.
///
/// Whitespace is ignored while matching. Among several matches, the one whose surroundings agree most with the
/// stored prefix and suffix wins, then the one closest to the old offset. A quote under 16 units
/// that agrees with none of its context there is not moved (null). A range longer than its (capped) quote keeps
/// its old length. A point (bookmark) is found by the text after it.
({int start, int end})? reanchor(
  TextRange range, {
  required int chapter,
  required String chapterText,
}) {
  final quote = range.quote;
  if (quote == null) return null;
  final q = _squeezed(quote);
  if (q.isEmpty) return null;
  final hay = _squeeze(chapterText);
  final p = _squeezed(range.prefix ?? '');
  final sfx = _squeezed(range.suffix ?? '');
  final oldOffset = range.start.chapter == chapter ? range.start.offset : 0;
  final textLen = chapterText.isEmpty ? 1 : chapterText.length;

  int? best;
  var bestScore = double.negativeInfinity;
  var bestAgreement = 0;
  var at = hay.text.indexOf(q);
  var seen = 0;
  while (at >= 0 && seen < 10000) {
    seen++;
    var before = 0;
    while (before < p.length &&
        at - 1 - before >= 0 &&
        hay.text.codeUnitAt(at - 1 - before) ==
            p.codeUnitAt(p.length - 1 - before)) {
      before++;
    }
    var after = 0;
    final endAt = at + q.length;
    while (after < sfx.length &&
        endAt + after < hay.text.length &&
        hay.text.codeUnitAt(endAt + after) == sfx.codeUnitAt(after)) {
      after++;
    }
    final distance = (hay.map[at] - oldOffset).abs() / textLen;
    final score = before + after - distance;
    if (score > bestScore) {
      bestScore = score;
      best = at;
      bestAgreement = before + after;
    }
    at = hay.text.indexOf(q, at + 1);
  }
  if (best == null) return null;
  // A short quote ("Yes.") can match anywhere: without any agreement with its stored context (when there is context
  // to agree with) it is not moved, it stays lost ("text not found").
  if (q.length < _minQuoteWithoutContext &&
      (p.isNotEmpty || sfx.isNotEmpty) &&
      bestAgreement == 0) {
    return null;
  }
  var start = hay.map[best];
  // Give back the whitespace the quote starts and ends with, where the text has it too.
  var lead = 0;
  while (lead < quote.length && isTextSpace(quote.codeUnitAt(lead))) {
    lead++;
  }
  for (var i = 0; i < lead && start > 0; i++) {
    if (!isTextSpace(chapterText.codeUnitAt(start - 1))) break;
    start--;
  }
  if (range.start == range.end) return (start: start, end: start);
  var end = hay.map[best + q.length - 1] + 1;
  var trail = 0;
  while (trail < quote.length &&
      isTextSpace(quote.codeUnitAt(quote.length - 1 - trail))) {
    trail++;
  }
  for (var i = 0; i < trail && end < chapterText.length; i++) {
    if (!isTextSpace(chapterText.codeUnitAt(end))) break;
    end++;
  }
  // A quote capped at maxQuoteLength: the range keeps its old length.
  if (range.start.chapter == range.end.chapter) {
    final oldLength = range.end.offset - range.start.offset;
    if (oldLength > quote.length) {
      end = (start + oldLength).clamp(end, chapterText.length);
    }
  }
  return (start: start, end: end);
}
