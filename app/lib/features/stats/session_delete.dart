import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../common/confirm_sheet.dart';
import '../common/undo_snackbar.dart';
import 'stats_format.dart';
import 'stats_providers.dart' show bookSessionsProvider;

/// Deletes one reading session with an undo window (T726). It is written as a tombstone (`deleted: true`, which wins
/// every merge, docs/modules/stats.md) only when the window ends; stats and the time left recompute at once.
void deleteSessionWithUndo(
  BuildContext context,
  WidgetRef ref,
  ReadingSession s,
  SessionsRepo repo, {
  bool snack = true,
}) => deleteWithUndo(
  context,
  ref,
  id: s.id,
  message: 'Session deleted',
  commit: () => repo.save(s.copyWith(deleted: true)),
  snack: snack,
);

/// Asks, then deletes every session of [bookId] on every device. The confirmation is the guard: no undo.
Future<bool> deleteAllSessions(
  BuildContext context,
  WidgetRef ref,
  SessionsRepo repo,
  String bookId,
) async {
  final all = ref.read(bookSessionsProvider(bookId)).value ?? const [];
  if (all.isEmpty) return false;
  final total = Duration(
    seconds: all.fold<int>(0, (n, s) => n + s.activeSeconds),
  );
  final answer = await showConfirmSheet(
    context,
    title: 'Delete ${all.length} reading session${all.length == 1 ? '' : 's'}?',
    body:
        '${formatDuration(total)} of reading time is removed from this '
        "book's history and from your stats. This cannot be undone.",
    confirmLabel: 'Delete',
  );
  if (answer == null) return false;
  for (final s in all) {
    await repo.save(s.copyWith(deleted: true));
  }
  return true;
}
