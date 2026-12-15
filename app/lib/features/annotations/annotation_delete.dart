import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../common/confirm_sheet.dart';
import '../common/undo_snackbar.dart';

/// Deletes [a] with an undo window (T724): it disappears from every list and from the page at once, and is written
/// as a tombstone when the window ends. A sheet passes `snack: false` and shows an `UndoBanner` itself.
void deleteAnnotationWithUndo(
  BuildContext context,
  WidgetRef ref,
  Annotation a,
  AnnotationsRepo repo, {
  bool snack = true,
  double bottomInset = 0,
}) => deleteWithUndo(
  context,
  ref,
  id: a.id,
  message: switch (a.kind) {
    AnnotationKind.bookmark => 'Bookmark removed',
    AnnotationKind.note => 'Note deleted',
    AnnotationKind.highlight => 'Highlight deleted',
  },
  commit: () => repo.delete(a.id),
  snack: snack,
  bottomInset: bottomInset,
);

/// Asks, then deletes every highlight, note and bookmark of [bookId]. The confirmation is the guard: no undo.
Future<bool> deleteAllAnnotations(
  BuildContext context,
  AnnotationsRepo repo,
  String bookId,
) async {
  final all = await repo.watchBook(bookId).first;
  if (all.isEmpty || !context.mounted) return false;
  final n = all.length;
  final answer = await showConfirmSheet(
    context,
    title: 'Delete all $n highlights, notes and bookmarks?',
    body: 'They are removed from this book. This cannot be undone.',
    confirmLabel: 'Delete all',
  );
  if (answer == null) return false;
  for (final a in all) {
    await repo.delete(a.id);
  }
  return true;
}
