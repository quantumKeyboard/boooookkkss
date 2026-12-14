import 'dart:async';

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_ffi/reader_ffi.dart';

import '../reader/reader_providers.dart';
import '../reader/reader_screen.dart' show openedBookProvider;

/// ADR 0004's fallback, run once per chapter per open: each annotation that starts in the chapter is compared with
/// the chapter text at its offsets; a mismatch is re-anchored by its quote (this chapter, then its neighbours) and
/// written back; one that cannot be found is reported as orphaned and left as it is.
final class AnnotationVerifier {
  AnnotationVerifier({
    required this.doc,
    required this.repo,
    required this.onOrphaned,
  });

  final BookDocument doc;
  final AnnotationsRepo repo;
  final void Function(String annotationId) onOrphaned;
  final _verified = <int>{};

  /// Verifies [chapter]'s annotations the first time it is asked (later calls return at once).
  Future<void> ensure(int chapter, List<Annotation> annotations) {
    if (!_verified.add(chapter)) return Future.value();
    return _verify(chapter, annotations).catchError((Object _) {
      _verified.remove(chapter); // try again next time
    });
  }

  Future<void> _verify(int chapter, List<Annotation> annotations) async {
    final mine = [
      for (final a in annotations)
        if (a.range.start.chapter == chapter && a.range.quote != null) a,
    ];
    if (mine.isEmpty) return;
    final len = await doc.chapterLength(chapter);
    for (final a in mine) {
      final quote = a.range.quote!;
      final s = a.range.start.offset;
      if (s <= len) {
        final at = await doc.chapterTextRange(
          chapter,
          s,
          (s + quote.length).clamp(s, len),
        );
        if (quoteMatches(a.range, at)) continue;
      }
      await _repair(a);
    }
  }

  final _texts = <int, String>{};

  Future<String> _text(int chapter) async => _texts[chapter] ??= await doc
      .chapterTextRange(chapter, 0, await doc.chapterLength(chapter));

  Future<void> _repair(Annotation a) async {
    final c = a.range.start.chapter;
    for (final chapter in [c, c - 1, c + 1]) {
      if (chapter < 0 || chapter >= doc.info.chapterCount) continue;
      final found = reanchor(
        a.range,
        chapter: chapter,
        chapterText: await _text(chapter),
      );
      if (found == null) continue;
      final r = a.range;
      Anchor at(int offset) =>
          Anchor(bookId: a.bookId, chapter: chapter, offset: offset);
      final sameChapter = r.start.chapter == r.end.chapter;
      await repo.update(
        a.copyWith(
          range: TextRange(
            start: at(found.start),
            end: sameChapter ? at(found.end) : r.end,
            quote: r.quote,
            prefix: r.prefix,
            suffix: r.suffix,
          ),
        ),
      );
      return;
    }
    onOrphaned(a.id);
  }
}

/// Ids of annotations whose text could not be found in this open of the book.
final orphanedAnnotationsProvider = NotifierProvider.autoDispose
    .family<OrphanedAnnotations, Set<String>, String>(OrphanedAnnotations.new);

class OrphanedAnnotations extends Notifier<Set<String>> {
  OrphanedAnnotations(this.bookId);

  final String bookId;

  @override
  Set<String> build() => const {};

  void add(String id) {
    if (!state.contains(id)) state = {...state, id};
  }
}

/// The verifier of an open book; null until the book and the database are ready.
final annotationVerifierProvider = Provider.autoDispose
    .family<AnnotationVerifier?, String>((ref, bookId) {
      final opened = ref.watch(openedBookProvider(bookId)).value;
      final db = ref.watch(appDatabaseProvider).value;
      if (opened == null || db == null) return null;
      // Keeps the orphan set alive while the book is open (listening does not rebuild this provider).
      ref.listen(orphanedAnnotationsProvider(bookId), (_, _) {});
      return AnnotationVerifier(
        doc: opened.doc,
        repo: db.annotations,
        onOrphaned: (id) =>
            ref.read(orphanedAnnotationsProvider(bookId).notifier).add(id),
      );
    });
