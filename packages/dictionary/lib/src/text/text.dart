/// Pure text helpers for the vocabulary: the sentence around a word and the words of a text.
library;

/// Longest result of [sentenceAround], in UTF-16 code units.
const maxSentenceLength = 400;

const _terminators = '.!?…';
const _fullWidthTerminators = '。！？'; // 。！？
const _closers = '"\'”’»)]」』'; // " ' ” ’ » ) ] 」 』
const _abbreviations = {
  'mr',
  'mrs',
  'ms',
  'dr',
  'st',
  'prof',
  'sr',
  'jr',
  'vs',
  'mt',
  'fig',
  'cf',
  'e.g',
  'i.e', //
  'gen', 'col', 'capt', 'lt', 'sgt', 'rev', 'hon', 'mme', 'messrs',
};

bool _isSpace(int c) =>
    c == 0x20 ||
    (c >= 0x09 && c <= 0x0D) ||
    c == 0xA0 ||
    c == 0x2028 ||
    c == 0x2029 ||
    c == 0x3000;

bool _isLetter(int c) =>
    (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c > 0xBF;

bool _isLower(String ch) => ch != ch.toUpperCase() && ch == ch.toLowerCase();

/// If a sentence ends at the terminator or line break at [i], the index just after it (closing quotes and brackets
/// included), else -1.
int _boundaryEnd(String t, int i) {
  final c = t[i];
  if (c == '\n') return i + 1;
  var j = i + 1;
  if (_fullWidthTerminators.contains(c)) {
    while (j < t.length && _closers.contains(t[j])) {
      j++;
    }
    return j;
  }
  if (!_terminators.contains(c)) return -1;
  var runStart = i;
  while (runStart > 0 && _terminators.contains(t[runStart - 1])) {
    runStart--;
  }
  while (j < t.length && _terminators.contains(t[j])) {
    j++;
  }
  while (j < t.length && _closers.contains(t[j])) {
    j++;
  }
  if (j < t.length && !_isSpace(t.codeUnitAt(j))) return -1; // "3.14", "e.g.x"
  if (c == '.' && runStart == i && _isAbbreviation(t, i, j)) return -1;
  return j;
}

bool _isAbbreviation(String t, int dot, int after) {
  var k = dot;
  while (k > 0 && (_isLetter(t.codeUnitAt(k - 1)) || t[k - 1] == '.')) {
    k--;
  }
  final token = t.substring(k, dot);
  if (token.isEmpty) return false;
  final lower = token.toLowerCase();
  if (_abbreviations.contains(lower)) return true;
  if (token.length == 1 && token != token.toLowerCase()) {
    return true; // an initial: "J. R. Smith"
  }
  if (lower == 'etc') {
    var n = after;
    while (n < t.length && _isSpace(t.codeUnitAt(n))) {
      n++;
    }
    return n < t.length && _isLower(t[n]);
  }
  return false;
}

final _spaces = RegExp(r'[\s 　]+');

String _squash(String s) => s.replaceAll(_spaces, ' ');

bool _isLowSurrogate(int c) => c >= 0xDC00 && c <= 0xDFFF;
bool _isHighSurrogate(int c) => c >= 0xD800 && c <= 0xDBFF;

/// The sentence of [chapterText] that contains the range [start, end): from the previous sentence end (. ! ? … 。！？ or
/// a line break; closing quotes stay with their sentence; not after abbreviations such as "Mr." or an initial) to the
/// next, trimmed, white space collapsed. Capped at [maxSentenceLength] code units: a longer sentence is cut near the
/// word at word boundaries and marked with "…". Offsets are clamped to the text.
String sentenceAround(String chapterText, int start, int end) {
  final t = chapterText;
  if (t.isEmpty) return '';
  var a = start.clamp(0, t.length);
  var b = end.clamp(0, t.length);
  if (b < a) {
    final x = a;
    a = b;
    b = x;
  }
  var ss = 0;
  for (var i = a - 1; i >= 0; i--) {
    final e = _boundaryEnd(t, i);
    if (e < 0 || e > a) continue;
    ss = e;
    break;
  }
  while (ss < a && _isSpace(t.codeUnitAt(ss))) {
    ss++;
  }
  var se = t.length;
  for (var i = b; i < t.length; i++) {
    final e = _boundaryEnd(t, i);
    if (e >= 0) {
      se = e;
      break;
    }
  }
  final pre = _squash(t.substring(ss, a));
  final mid = _squash(t.substring(a, b));
  final post = _squash(t.substring(b, se));
  final whole = (pre + mid + post).trim();
  if (whole.length <= maxSentenceLength) return whole;
  return _cut(pre.trimLeft(), mid.trim(), post.trimRight());
}

String _cut(String pre, String word, String post) {
  const room = maxSentenceLength - 2; // two ellipses
  if (word.length >= room) {
    var w = word.substring(0, maxSentenceLength);
    if (_isHighSurrogate(w.codeUnitAt(w.length - 1))) {
      w = w.substring(0, w.length - 1);
    }
    return w;
  }
  final budget = room - word.length;
  var left = pre.length < budget ~/ 2 ? pre.length : budget ~/ 2;
  var right = post.length < budget - left ? post.length : budget - left;
  left = pre.length < budget - right ? pre.length : budget - right;

  var before = pre.substring(pre.length - left);
  final cutBefore = left < pre.length;
  if (cutBefore) {
    if (_isLowSurrogate(before.codeUnitAt(0))) before = before.substring(1);
    final partial =
        !_isSpace(pre.codeUnitAt(pre.length - left - 1)) &&
        before.isNotEmpty &&
        !_isSpace(before.codeUnitAt(0));
    if (partial) {
      final sp = before.indexOf(' ');
      if (sp >= 0 && sp < 40) before = before.substring(sp + 1);
    }
  }
  var after = post.substring(0, right);
  final cutAfter = right < post.length;
  if (cutAfter) {
    if (after.isNotEmpty &&
        _isHighSurrogate(after.codeUnitAt(after.length - 1))) {
      after = after.substring(0, after.length - 1);
    }
    final partial =
        after.isNotEmpty &&
        !_isSpace(after.codeUnitAt(after.length - 1)) &&
        !_isSpace(post.codeUnitAt(right));
    if (partial) {
      final sp = after.lastIndexOf(' ');
      if (sp >= 0 && after.length - sp <= 40) after = after.substring(0, sp);
    }
  }
  return '${cutBefore ? '…' : ''}$before$word$after${cutAfter ? '…' : ''}'
      .trim();
}

final _word = RegExp(r"[\p{L}\p{M}]+(?:['’\-][\p{L}\p{M}]+)*", unicode: true);

/// The words of [text] as (start, end) UTF-16 offsets, in order: runs of letters (any script) with an apostrophe,
/// a curly apostrophe or a hyphen allowed between letters. Digits, punctuation and emoji are not words.
List<({int start, int end})> wordSpans(String text) => [
  for (final m in _word.allMatches(text)) (start: m.start, end: m.end),
];
