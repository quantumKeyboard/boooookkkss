import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'pending_deletes.dart';

/// "Highlight deleted · Undo" inside a sheet (T724), for the last delete while its undo window is open. Colours come
/// from the sheet's own theme ([text], [dim]) so it suits the reader's themes.
class UndoBanner extends ConsumerWidget {
  const UndoBanner({super.key, required this.text, required this.dim});

  final Color text;
  final Color dim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(lastDeletedProvider);
    final pending = ref.watch(pendingDeletesProvider);
    if (last == null || !pending.contains(last.id)) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('undo.banner'),
      padding: const EdgeInsets.symmetric(
        horizontal: BkSpacing.s16,
        vertical: BkSpacing.s8,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(BkRadii.card),
        border: Border.all(color: dim.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              last.message,
              style: BkText.bodySmall.copyWith(color: text),
            ),
          ),
          GestureDetector(
            key: const Key('undo.banner.undo'),
            behavior: HitTestBehavior.opaque,
            onTap: () =>
                ref.read(pendingDeletesProvider.notifier).undo(last.id),
            child: Padding(
              padding: const EdgeInsets.all(BkSpacing.s8),
              child: Text(
                'Undo',
                style: BkText.label.copyWith(
                  color: text,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
