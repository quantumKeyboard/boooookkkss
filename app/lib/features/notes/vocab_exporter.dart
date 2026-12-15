import 'dart:isolate';

import 'package:annotations/annotations.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../annotations/annotation_providers.dart';
import '../annotations/export_target.dart';
import '../annotations/exporter.dart';
import '../annotations/location.dart';
import '../reader/reader_providers.dart';

/// The folder of the notes folder that holds one note per saved word.
const vocabularyFolder = 'Vocabulary';

/// Writes a saved word's note into the notes folder's `Vocabulary/`: `<lemma>.md`, rewritten when its cards change and
/// deleted when the last one is gone. Shares [books]' write queue (one export at a time) and its book names, so the
/// `[[links]]` in a note are the names of the files in `Books/`.
final class VocabExporter {
  VocabExporter({
    required this.db,
    required this.books,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final AnnotationExporter books;
  final DateTime Function() _clock;

  /// Writes the note of [lemma] (any case), or deletes it when no card is left. Returns the file name.
  Future<String> exportWord(String lemma, ExportTarget notes) =>
      books.serial(() async {
        final names = await books.bookNoteNames();
        return _exportWord(
          lemma.toLowerCase(),
          await notes.subfolder(vocabularyFolder),
          names,
          <String, ({List<OutlineItem> outline, bool fixedLayout})>{},
        );
      });

  /// Writes a note for every saved word; returns how many.
  Future<int> exportAll(ExportTarget notes) => books.serial(() async {
    final names = await books.bookNoteNames();
    final target = await notes.subfolder(vocabularyFolder);
    final lemmas = <String>{
      for (final c in await db.vocab.watchAll().first) c.lemma,
    };
    final outlines =
        <String, ({List<OutlineItem> outline, bool fixedLayout})>{};
    for (final lemma in lemmas) {
      await _exportWord(lemma, target, names, outlines);
    }
    return lemmas.length;
  });

  Future<String> _exportWord(
    String lemma,
    ExportTarget target,
    Map<String, String> names,
    Map<String, ({List<OutlineItem> outline, bool fixedLayout})> outlines,
  ) async {
    final file = exportWordFileName(lemma);
    final cards = await db.vocab.watchLemma(lemma).first;
    if (cards.isEmpty) {
      await target.delete(file);
      return file;
    }
    final exportCards = <VocabExportCard>[];
    for (final card in cards) {
      final bookId = card.bookId;
      final start = card.range?.start;
      String? where;
      if (bookId != null && start != null) {
        final info = outlines[bookId] ??= await _outline(bookId);
        where = locationLabel(
          info.outline,
          start,
          fixedLayout: info.fixedLayout,
        );
      }
      exportCards.add(
        VocabExportCard(
          card: card,
          bookNoteName: bookId == null ? null : names[bookId],
          location: where,
        ),
      );
    }
    final now = _clock();
    final content = await Isolate.run(
      () => renderVocabNote(lemma, exportCards, now: now),
    );
    await target.write(file, content);
    return file;
  }

  /// The book's outline for location labels; "Part N" labels when the book cannot be opened here.
  Future<({List<OutlineItem> outline, bool fixedLayout})> _outline(
    String bookId,
  ) async {
    try {
      return await books.outline(bookId);
    } on Object {
      return (outline: const <OutlineItem>[], fixedLayout: false);
    }
  }
}

final vocabExporterProvider = FutureProvider<VocabExporter>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final books = await ref.watch(annotationExporterProvider.future);
  return VocabExporter(db: db, books: books);
});
