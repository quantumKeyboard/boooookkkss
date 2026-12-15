import 'package:data/data.dart';

import '../annotations/export_target.dart';
import '../annotations/exporter.dart';
import 'notes_settings.dart';

/// What one run of [NotesMigration] did.
final class MigrationResult {
  const MigrationResult({
    this.moved = 0,
    this.failures = const [],
    this.skipped = false,
  });

  /// Flat files exported into `Books/` and deleted.
  final int moved;

  /// One line per file that could not be moved (its flat file is still there).
  final List<String> failures;

  /// True when the folder was already on the new layout and nothing was looked at.
  final bool skipped;
}

/// The book id in a Markdown file's frontmatter (`book_id: "…"` between the opening and closing `---` lines); null for a
/// file without frontmatter or without that line.
String? bookIdOf(String markdown) {
  final text = markdown.startsWith('﻿') ? markdown.substring(1) : markdown;
  final lines = text.split('\n');
  if (lines.isEmpty || lines.first.trimRight() != '---') return null;
  for (var i = 1; i < lines.length; i++) {
    final line = lines[i].trimRight();
    if (line == '---') return null;
    final m = _bookId.firstMatch(line);
    if (m != null) {
      return m.group(1)!.replaceAll(r'\"', '"').replaceAll(r'\\', r'\');
    }
  }
  return null;
}

final _bookId = RegExp(r'^book_id:\s*"((?:[^"\\]|\\.)*)"\s*$');

/// Moves the flat `<title>.md` annotation files of Phase 5 into `Books/` (docs/modules/dictionary.md, "The notes
/// folder"). Only a file whose frontmatter names a book of this library is touched; its book is exported afresh into
/// `Books/` first and the flat file is deleted only after that write succeeded. Everything else in the folder is left
/// alone.
final class NotesMigration {
  NotesMigration({
    required this.db,
    required this.exporter,
    required this.settings,
  });

  final AppDatabase db;
  final AnnotationExporter exporter;
  final NotesSettings settings;

  /// Runs once per folder: when every file moved the layout version becomes 2; a failure leaves it at 1 so the next
  /// start tries again.
  Future<MigrationResult> run(ExportTarget notes) async {
    if (await settings.layoutVersion() >= 2) {
      return const MigrationResult(skipped: true);
    }
    final library = {
      for (final e in await db.library.watchEntries().first) e.book.id,
    };
    var moved = 0;
    final failures = <String>[];
    for (final name in await notes.list()) {
      if (!name.toLowerCase().endsWith('.md')) continue;
      try {
        final id = bookIdOf(await notes.read(name) ?? '');
        if (id == null || !library.contains(id)) continue;
        await exporter.exportBook(id, notes);
        await notes.delete(name);
        moved++;
      } on Object catch (e) {
        failures.add('$name: $e');
      }
    }
    if (failures.isEmpty) await settings.setLayoutVersion(2);
    return MigrationResult(moved: moved, failures: failures);
  }
}
