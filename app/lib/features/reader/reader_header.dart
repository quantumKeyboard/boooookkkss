import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Height of the header band below the safe area (VISUAL_SPEC §5.5).
const readerHeaderHeight = 56.0;

/// The reader's header band: the book title, `A` (reader sheet) and `×` (close). Nothing else.
class ReaderHeader extends StatelessWidget {
  const ReaderHeader({
    super.key,
    required this.title,
    required this.theme,
    required this.onSettings,
    required this.onClose,
    this.caption,
  });

  final String title;
  final ReaderTheme theme;
  final VoidCallback onSettings;
  final VoidCallback onClose;

  /// "34 % · 2 h 10 min left" under the title (T720); null shows the title alone.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final rule = theme.headerRule;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.headerBand,
        border: rule == null ? null : Border(bottom: BorderSide(color: rule)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: SizedBox(
          height: readerHeaderHeight,
          child: Row(
            children: [
              const SizedBox(width: BkSpacing.s20),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      key: const Key('reader.title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BkText.title.copyWith(color: theme.text),
                    ),
                    if (caption != null)
                      Text(
                        caption!,
                        key: const Key('reader.caption'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BkText.bodySmall.copyWith(
                          color: theme.text.withValues(alpha: 0.62),
                        ),
                      ),
                  ],
                ),
              ),
              _HeaderButton(
                key: const Key('reader.settings'),
                tooltip: 'Reading settings',
                onTap: onSettings,
                child: Text(
                  'A',
                  style: BkText.title.copyWith(color: theme.text),
                ),
              ),
              _HeaderButton(
                key: const Key('reader.close'),
                tooltip: 'Close book',
                onTap: onClose,
                child: Icon(Icons.close, size: 22, color: theme.text),
              ),
              const SizedBox(width: BkSpacing.s8),
            ],
          ),
        ),
      ),
    );
  }
}

/// A 48 dp hit area with no fill.
class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(dimension: 48, child: Center(child: child)),
    ),
  );
}
