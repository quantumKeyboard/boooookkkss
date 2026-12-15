import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'pending_deletes.dart';

/// Deletes [id] with an undo (T723): hides it at once, shows "[message]  Undo" for the undo window and writes
/// [commit] when the window ends. [bottomInset] lifts the bar above a floating tab bar or pill. A sheet passes
/// `snack: false` and shows an [UndoBanner] inside itself (a snackbar would be behind the sheet's scrim).
void deleteWithUndo(
  BuildContext context,
  WidgetRef ref, {
  required String id,
  required String message,
  required DeleteCommit commit,
  double bottomInset = 0,
  bool snack = true,
}) {
  final pending = ref.read(pendingDeletesProvider.notifier);
  pending.schedule(id, commit);
  ref.read(lastDeletedProvider.notifier).set(id, message);
  if (!snack) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        key: const Key('undo.snackbar'),
        content: Text(
          message,
          style: BkText.body.copyWith(color: BkColors.textHi),
        ),
        duration: ref.read(undoWindowProvider),
        behavior: SnackBarBehavior.floating,
        backgroundColor: BkColors.surface2,
        elevation: 0,
        margin: EdgeInsets.fromLTRB(
          BkSpacing.s16,
          0,
          BkSpacing.s16,
          BkSpacing.s16 + bottomInset,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BkRadii.card),
          side: const BorderSide(color: BkColors.line),
        ),
        action: SnackBarAction(
          label: 'Undo',
          textColor: BkColors.tealLight,
          onPressed: () => pending.undo(id),
        ),
      ),
    );
}
