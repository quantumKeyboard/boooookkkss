import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../common/undo_snackbar.dart';

/// Removes a saved word with an undo window (T725): it leaves the Vault at once and is written as a tombstone when the
/// window ends (the exporter then drops its note when the last card of the word goes).
void deleteVocabWithUndo(
  BuildContext context,
  WidgetRef ref,
  VocabCard card,
  VocabRepo repo, {
  bool snack = true,
  double bottomInset = 0,
}) => deleteWithUndo(
  context,
  ref,
  id: card.id,
  message: '"${card.word}" removed',
  commit: () => repo.delete(card.id),
  snack: snack,
  bottomInset: bottomInset,
);
