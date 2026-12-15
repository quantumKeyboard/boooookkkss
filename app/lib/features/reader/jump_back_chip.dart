import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// How long the chip stays after a jump.
const jumpBackChipLifetime = Duration(seconds: 8);

/// "Back to where you were" (T719): a small pill in the reader's own theme (no teal, no gradient, fade only) shown
/// after a long jump. Tapping it returns to the position the jump left.
class JumpBackChip extends StatelessWidget {
  const JumpBackChip({super.key, required this.theme, required this.onTap});

  final ReaderTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Back to where you were',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(
          horizontal: BkSpacing.s16,
          vertical: BkSpacing.s8,
        ),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: BorderRadius.circular(BkRadii.button),
          border: Border.all(color: theme.text.withValues(alpha: 0.18)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.arrow_back, size: 18, color: theme.text),
            const SizedBox(width: BkSpacing.s8),
            Text(
              'Back to where you were',
              style: BkText.label.copyWith(color: theme.text),
            ),
          ],
        ),
      ),
    ),
  );
}
