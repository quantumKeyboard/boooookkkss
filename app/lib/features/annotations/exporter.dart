import 'dart:isolate';

import 'package:annotations/annotations.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';

import 'export_target.dart';
import 'location.dart';

/// A book's outline and whether it is fixed-layout (for location labels).
typedef OutlineLoader =
    Future<({List<OutlineItem> outline, bool fixedLayout})> Function(
      String bookId,
    );

/// Reads the full text of [annotations] (all of one book) from the book: id → text. Throws when the book cannot be read.
typedef FullTextLoader = Future<Map<String, String>> Function(
  String bookId,
  List<Annotation> annotations,
);

/// Whether [a]'s stored quote is shorter than its range: capped at [maxQuoteLength], or crossing chapters (the quote
/// holds only the first chapter's part). Its export needs the text read from the book.
bool needsFullText(Annotation a) {
  if (a.kind == AnnotationKind.bookmark) return false;
  final r = a.range;
  if (r.start.chapter != r.end.chapter) return true;
  return r.end.offset - r.start.offset > (r.quote?.length ?? 0);
}

/// The folder of the notes folder that holds the books' annotation files.
const booksFolder = 'Books';

/// Renders a book's annotations as Markdown and writes them to an [ExportTarget]'s `Books/` folder. One file per book; its name is
/// stable: books are named in the order they joined the library, so a later book with the same title gets the
/// " - author" (or id) suffix, never an earlier one.
final class AnnotationExporter {
  AnnotationExporter({
    required this.db,
    required this.outline,
    this.fullText,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final OutlineLoader outline;

  /// Full text of long and cross-chapter highlights (T518/T519); without it, or when it fails, their stored quote is
  /// exported followed by "…".
  final FullTextLoader? fullText;
  final DateTime Function() _clock;

  /// One export at a time: manual exports, auto-sync and its catch-up share this queue, so two writes of one file never
  /// overlap (they would share its temp file).
  Future<void> _lock = Future.value();

  /// Runs [run] after every export queued before it (the vocabulary exporter shares this queue).
  Future<T> serial<T>(Future<T> Function() run) {
    final done = _lock.then((_) => run());
    _lock = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// The name of every book's note in `Books/` (book id → file name, with `.md`): the names `[[links]]` point at.
  Future<Map<String, String>> bookNoteNames() async => (await _books()).names;

  /// Writes [bookId]'s file; returns its name.
  Future<String> exportBook(String bookId, ExportTarget target) =>
      serial(() => _exportBook(bookId, target));

  /// Writes a file for every book that has annotations; returns how many.
  Future<int> exportAll(ExportTarget target) =>
      serial(() => _exportAll(target));

  Future<String> _exportBook(String bookId, ExportTarget notes) async {
    final books = await _books();
    final book = books.books[bookId];
    if (book == null) throw StateError('No book $bookId');
    await _write(
      book,
      books.names[bookId]!,
      await notes.subfolder(booksFolder),
    );
    return books.names[bookId]!;
  }

  Future<int> _exportAll(ExportTarget notes) async {
    final books = await _books();
    final target = await notes.subfolder(booksFolder);
    var written = 0;
    for (final id in books.books.keys) {
      final book = books.books[id]!;
      if (await _write(book, books.names[id]!, target, always: false)) {
        written++;
      }
    }
    return written;
  }

  /// Writes the file; false (and nothing written) when the book has no annotations, [always] is false and no file of
  /// that name exists yet. A file that exists is rewritten even when the book has none left (T724: deleting the last
  /// annotation must not leave the deleted quotes in the owner's notes folder).
  Future<bool> _write(
    ExportBook book,
    String fileName,
    ExportTarget target, {
    bool always = true,
  }) async {
    var annotations = await db.annotations.watchBook(book.id).first;
    if (annotations.isEmpty && !always && await target.read(fileName) == null) {
      return false;
    }
    annotations = await _withFullText(book.id, annotations);
    final (:outline, :fixedLayout) = await this.outline(book.id);
    final now = _clock();
    final content = await Isolate.run(
      () => renderMarkdown(
        book,
        annotations,
        location: (a) => locationLabel(outline, a, fixedLayout: fixedLayout),
        now: now,
      ),
    );
    await target.write(fileName, content);
    return true;
  }

  Future<({Map<String, ExportBook> books, Map<String, String> names})>
  _books() async {
    final entries = [...await db.library.watchEntries().first]
      ..sort((a, b) {
        final c = a.book.addedAt.compareTo(b.book.addedAt);
        return c != 0 ? c : a.book.id.compareTo(b.book.id);
      });
    final tagNames = {
      for (final t in await db.tags.watchAll().first) t.id: t.name,
    };
    final books = <String, ExportBook>{};
    final names = <String, String>{};
    final taken = <String>{};
    for (final e in entries) {
      final b = e.book;
      final book = ExportBook(
        id: b.id,
        title: b.title ?? 'Untitled',
        author: b.author,
        tags: [for (final id in e.tagIds) ?tagNames[id]]..sort(),
        format: b.format,
        addedAt: b.addedAt,
      );
      final name = exportFileName(book, taken: taken);
      taken.add(name);
      books[b.id] = book;
      names[b.id] = name;
    }
    return (books: books, names: names);
  }

  Future<List<Annotation>> _withFullText(
    String bookId,
    List<Annotation> annotations,
  ) async {
    final needing = annotations.where(needsFullText).toList();
    if (needing.isEmpty) return annotations;
    var texts = const <String, String>{};
    final load = fullText;
    if (load != null) {
      try {
        texts = await load(bookId, needing);
      } on Object {
        // The book is not readable here (moved, not on this device): stored quotes, marked as cut.
      }
    }
    return [
      for (final a in annotations)
        if (!needsFullText(a))
          a
        else
          a.copyWith(
            range: TextRange(
              start: a.range.start,
              end: a.range.end,
              quote: texts[a.id] ?? '${a.range.quote ?? ''}…',
              prefix: a.range.prefix,
              suffix: a.range.suffix,
            ),
          ),
    ];
  }
}
