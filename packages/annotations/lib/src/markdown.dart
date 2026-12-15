import 'package:domain/domain.dart';

part 'vocab_markdown.dart';

/// What an export knows about a book.
final class ExportBook {
  const ExportBook({
    required this.id,
    required this.title,
    required this.format,
    this.author,
    this.tags = const [],
    this.addedAt,
  });

  final String id;
  final String title;
  final String? author;
  final List<String> tags;
  final BookFormat format;

  /// When the book joined the library (frontmatter `added:` when known).
  final DateTime? addedAt;
}

/// Where an annotation is, for people ("Chapter 3", "p. 12").
typedef LocationLabel = String Function(Anchor anchor);

String _yaml(String s) =>
    '"${s.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll('\n', r'\n')}"';

String _date(DateTime d) {
  final u = d.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${u.year}-${two(u.month)}-${two(u.day)}';
}

final _blockStart = RegExp(r'^(#|>|-|\+|\*|\d+[.)])');

/// A line that Markdown would read as a heading, quote, list or rule gets a backslash.
String _escapeLine(String line) =>
    _blockStart.hasMatch(line) ? '\\$line' : line;

/// One Markdown document for [book]: YAML frontmatter (title, author, tags, book_id, format, exported, counts), the
/// title, highlights and notes in reading order under a heading per location (each a `>` quote, its note, then
/// its colour and date), and the bookmarks as a list.
String renderMarkdown(
  ExportBook book,
  List<Annotation> annotations, {
  required LocationLabel location,
  required DateTime now,
}) {
  final sorted = [...annotations]
    ..sort((a, b) {
      final c = a.range.start.compareTo(b.range.start);
      return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
    });
  final marks = [
    for (final a in sorted)
      if (a.kind != AnnotationKind.bookmark) a,
  ];
  final bookmarks = [
    for (final a in sorted)
      if (a.kind == AnnotationKind.bookmark) a,
  ];
  final notes = marks.where((a) => a.kind == AnnotationKind.note).length;
  final out = StringBuffer()
    ..writeln('---')
    ..writeln('title: ${_yaml(book.title)}')
    ..writeln('author: ${_yaml(book.author ?? '')}')
    ..writeln('tags: [${book.tags.map(_yaml).join(', ')}]')
    ..writeln('book_id: ${_yaml(book.id)}')
    ..writeln('format: ${book.format.name}')
    ..write(book.addedAt == null ? '' : 'added: ${_date(book.addedAt!)}\n')
    ..writeln('exported: ${now.toUtc().toIso8601String()}')
    ..writeln('highlights: ${marks.length - notes}')
    ..writeln('notes: $notes')
    ..writeln('bookmarks: ${bookmarks.length}')
    ..writeln('---')
    ..writeln()
    ..writeln('# ${book.title}');
  final author = book.author;
  if (author != null && author.isNotEmpty) {
    out
      ..writeln()
      ..writeln('*$author*');
  }
  out
    ..writeln()
    ..writeln('## Highlights and notes');
  if (marks.isEmpty) {
    out
      ..writeln()
      ..writeln('_No highlights yet._');
  }
  String? heading;
  for (final a in marks) {
    final here = location(a.range.start);
    if (here != heading) {
      heading = here;
      out
        ..writeln()
        ..writeln('### $here');
    }
    out.writeln();
    final paragraphs = displayQuote(a.range.quote ?? '')
        .split('\n')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    for (var i = 0; i < paragraphs.length; i++) {
      if (i > 0) out.writeln('>');
      out.writeln('> ${_escapeLine(paragraphs[i])}');
    }
    final note = a.note?.trim();
    if (note != null && note.isNotEmpty) {
      out
        ..writeln()
        ..writeln(note);
    }
    out
      ..writeln()
      ..writeln(
        '*${[a.color.name, if (a.kind == AnnotationKind.note) 'note', _date(a.createdAt)].join(' · ')}*',
      );
  }
  if (bookmarks.isNotEmpty) {
    out
      ..writeln()
      ..writeln('## Bookmarks')
      ..writeln();
    for (final b in bookmarks) {
      final text = displayQuote(b.range.quote ?? '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final short = text.length > 60 ? text.substring(0, 60).trimRight() : text;
      out.writeln('- ${location(b.range.start)} — “$short…”');
    }
  }
  return out.toString();
}

bool _noSpaceScript(int c) =>
    (c >= 0x3000 && c <= 0x303F) || // CJK symbols and punctuation
    (c >= 0x3040 && c <= 0x30FF) || // Hiragana, Katakana
    (c >= 0x31F0 && c <= 0x31FF) || // Katakana extensions
    (c >= 0x3400 && c <= 0x4DBF) || // CJK extension A
    (c >= 0x4E00 && c <= 0x9FFF) || // CJK unified ideographs
    (c >= 0xF900 && c <= 0xFAFF) || // CJK compatibility ideographs
    (c >= 0xFF00 && c <= 0xFFEF) || // half/full-width forms
    (c >= 0x20000 && c <= 0x3FFFF); // CJK extensions B+

/// Quote text for people. Chapter text joins content with ' ' wherever the book had whitespace, including U+200B
/// (zero-width space, used between words in Chinese, Japanese and Thai). A ' ' between two characters of scripts
/// written without spaces (Han, Hiragana, Katakana) is dropped. Thai keeps its spaces: real ones separate phrases
/// there and cannot be told apart from U+200B in chapter text (harness/proposals/511-zwsp-separator.md).
String displayQuote(String quote) {
  final runes = quote.runes.toList();
  final out = StringBuffer();
  for (var i = 0; i < runes.length; i++) {
    final c = runes[i];
    if (c == 0x20 &&
        i > 0 &&
        i + 1 < runes.length &&
        _noSpaceScript(runes[i - 1]) &&
        _noSpaceScript(runes[i + 1])) {
      continue;
    }
    out.writeCharCode(c);
  }
  return out.toString();
}

const _reserved = {
  'CON', 'PRN', 'AUX', 'NUL', //
  'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6', 'COM7', 'COM8', 'COM9',
  'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8', 'LPT9',
};

String _safe(String name) {
  var s = name
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F#^\[\]]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (s.length > 120) s = s.substring(0, 120).trim();
  s = s.replaceAll(RegExp(r'[. ]+$'), '');
  if (s.isEmpty) return 'Untitled';
  if (_reserved.contains(s.toUpperCase())) return '${s}_';
  return s;
}

/// The Markdown file name for [book]: its title made safe for Windows, Android and Obsidian (no `<>:"/\|?*#^[]`,
/// no control characters or trailing dots, not a reserved device name, at most 120 characters). When that name is
/// in [taken] (compared case-insensitively), " - author" is added, then the first 8 characters of the id.
String exportFileName(ExportBook book, {Set<String> taken = const {}}) {
  final lower = {for (final t in taken) t.toLowerCase()};
  final title = _safe(book.title);
  final candidates = [
    title,
    if (book.author case final a? when a.trim().isNotEmpty)
      _safe('$title - $a'),
    _safe('$title (${book.id.length > 8 ? book.id.substring(0, 8) : book.id})'),
  ];
  for (final c in candidates) {
    if (!lower.contains('$c.md'.toLowerCase())) return '$c.md';
  }
  return '${candidates.last}.md';
}
