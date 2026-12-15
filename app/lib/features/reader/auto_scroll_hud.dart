import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// Words for the seven speed steps (docs: "Slow ... Fast").
const autoScrollStepLabels = <String>[
  'Very slow',
  'Slow',
  'Relaxed',
  'Normal',
  'Brisk',
  'Fast',
  'Very fast',
];

/// How long the HUD stays before it fades; a pointer move or a tap brings it back.
const autoScrollHudLifetime = Duration(seconds: 3);

/// The auto-scroll controls (T735): `[ - ]  speed  [ + ]  [ stop ]` in a pill of the reader's own theme (no teal, no
/// gradient, fade only).
class AutoScrollHud extends StatelessWidget {
  const AutoScrollHud({
    super.key,
    required this.theme,
    required this.step,
    required this.onSlower,
    required this.onFaster,
    required this.onStop,
  });

  final ReaderTheme theme;

  /// Index into the seven speed steps.
  final int step;
  final VoidCallback onSlower;
  final VoidCallback onFaster;
  final VoidCallback onStop;

  static const slowerKey = Key('autoscroll.slower');
  static const fasterKey = Key('autoscroll.faster');
  static const stopKey = Key('autoscroll.stop');
  static const labelKey = Key('autoscroll.label');

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s8),
    decoration: BoxDecoration(
      color: theme.surface,
      borderRadius: BorderRadius.circular(BkRadii.button),
      border: Border.all(color: theme.text.withValues(alpha: 0.18)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Button(
          key: slowerKey,
          icon: Icons.remove,
          label: 'Slower',
          color: theme.text,
          onTap: onSlower,
        ),
        SizedBox(
          width: 92,
          child: Text(
            autoScrollStepLabels[step],
            key: labelKey,
            textAlign: TextAlign.center,
            style: BkText.label.copyWith(color: theme.text),
          ),
        ),
        _Button(
          key: fasterKey,
          icon: Icons.add,
          label: 'Faster',
          color: theme.text,
          onTap: onFaster,
        ),
        Container(
          width: 1,
          height: 20,
          margin: const EdgeInsets.symmetric(horizontal: BkSpacing.s4),
          color: theme.text.withValues(alpha: 0.18),
        ),
        _Button(
          key: stopKey,
          icon: Icons.stop,
          label: 'Stop auto-scroll',
          color: theme.text,
          onTap: onStop,
        ),
      ],
    ),
  );
}

class _Button extends StatelessWidget {
  const _Button({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Icon(icon, size: 22, color: color),
      ),
    ),
  );
}
