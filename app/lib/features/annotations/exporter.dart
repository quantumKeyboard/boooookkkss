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

/// Renders a book's annotations as Markdown and writes them to an [ExportTarget]. One file per book; its name is
/// stable: books are named in the order they joined the library, so a later book with the same title gets the
/// " - author" (or id) suffix, never an earlier one.
final class AnnotationExporter {
  AnnotationExporter({
    required this.db,
    required this.outline,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final OutlineLoader outline;
  final DateTime Function() _clock;

  /// Writes [bookId]'s file; returns its name.
  Future<String> exportBook(String bookId, ExportTarget target) async {
    final books = await _books();
    final book = books.books[bookId];
    if (book == null) throw StateError('No book $bookId');
    await _write(book, books.names[bookId]!, target);
    return books.names[bookId]!;
  }

  /// Writes a file for every book that has annotations; returns how many.
  Future<int> exportAll(ExportTarget target) async {
    final books = await _books();
    var written = 0;
    for (final id in books.books.keys) {
      final book = books.books[id]!;
      if (await _write(book, books.names[id]!, target, always: false)) {
        written++;
      }
    }
    return written;
  }

  /// Writes the file; false (and nothing written) when the book has no annotations and [always] is false.
  Future<bool> _write(
    ExportBook book,
    String fileName,
    ExportTarget target, {
    bool always = true,
  }) async {
    final annotations = await db.annotations.watchBook(book.id).first;
    if (annotations.isEmpty && !always) return false;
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
}
