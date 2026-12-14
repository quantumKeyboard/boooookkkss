import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';

import 'reader_style.dart';

/// The font sizes the size slider steps through (7 ticks, VISUAL_SPEC §5.6).
const readerSizeSteps = <double>[14, 16, 18, 20, 23, 26, 30];

/// Line height steps (VISUAL_SPEC §5.6).
const readerLineHeightSteps = <double>[1.4, 1.6, 1.9];

/// Margin steps, points (VISUAL_SPEC §5.6).
const readerMarginSteps = <double>[16, 28, 44];

/// Extra actions shown in the sheet's last row (contents, search, go-to).
typedef ReaderSheetAction = ({String label, Key key, VoidCallback onTap});

/// The reader sheet (VISUAL_SPEC §5.6): sun/moon, fonts, size; line spacing and margins; then the theme row, the
/// reading mode and the book actions. Fixed-layout books show fit instead of typography.
class ReaderSheet extends StatefulWidget {
  const ReaderSheet({
    super.key,
    required this.prefs,
    required this.reflowable,
    required this.onChanged,
    this.actions = const [],
    this.bottomInset = 0,
  });

  /// The bottom safe area, added below the sheet's own padding.
  final double bottomInset;

  final ReaderPrefs prefs;
  final bool reflowable;
  final ValueChanged<ReaderPrefs> onChanged;
  final List<ReaderSheetAction> actions;

  @override
  State<ReaderSheet> createState() => _ReaderSheetState();
}

class _ReaderSheetState extends State<ReaderSheet> {
  /// The slider's value while it is dragged; the prefs change (and the book relays out) on release.
  double? _dragSize;

  /// The selected font, scrolled into view in the font row.
  final _selectedFont = GlobalKey();

  @override
  void initState() {
    super.initState();
    _revealFont();
  }

  @override
  void didUpdateWidget(ReaderSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prefs.fontId != prefs.fontId) _revealFont();
  }

  void _revealFont() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final target = _selectedFont.currentContext;
    if (target != null && target.mounted) {
      unawaited(Scrollable.ensureVisible(target, alignment: 0.5));
    }
  });

  ReaderPrefs get prefs => widget.prefs;

  void _set(ReaderPrefs p) => widget.onChanged(p);

  void _toggleDayNight() {
    final dark = prefs.theme.isDark;
    _set(
      prefs.copyWith(themeId: dark ? prefs.lightThemeId : prefs.darkThemeId),
    );
  }

  void _pickTheme(ReaderTheme t) => _set(
    t.isDark
        ? prefs.copyWith(themeId: t.id, darkThemeId: t.id)
        : prefs.copyWith(themeId: t.id, lightThemeId: t.id),
  );

  @override
  Widget build(BuildContext context) {
    final theme = prefs.theme;
    return BottomSheetSurface(
      color: theme.surface,
      padding: EdgeInsets.fromLTRB(
        BkSpacing.s20,
        BkSpacing.s24,
        BkSpacing.s20,
        BkSpacing.s24 + widget.bottomInset,
      ),
      child: DefaultTextStyle(
        style: BkText.label.copyWith(color: theme.dim),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 56,
              child: Row(
                children: [
                  _RoundToggle(
                    key: const Key('sheet.dayNight'),
                    theme: theme,
                    icon: theme.isDark ? Icons.light_mode : Icons.dark_mode,
                    label: theme.isDark ? 'Light theme' : 'Dark theme',
                    onTap: _toggleDayNight,
                  ),
                  if (widget.reflowable) ...[
                    const SizedBox(width: BkSpacing.s12),
                    Expanded(child: _fontRow(theme)),
                    const SizedBox(width: BkSpacing.s12),
                    _sizeControl(theme),
                  ] else ...[
                    const SizedBox(width: BkSpacing.s12),
                    Expanded(
                      child: _Segmented<FixedFit>(
                        keyPrefix: 'sheet.fit',
                        theme: theme,
                        values: FixedFit.values,
                        selected: prefs.fit,
                        label: (f) =>
                            f == FixedFit.width ? 'Fit width' : 'Fit page',
                        onSelected: (f) => _set(prefs.copyWith(fit: f)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (widget.reflowable) ...[
              const SizedBox(height: BkSpacing.s16),
              Row(
                children: [
                  Expanded(
                    child: _Labelled(
                      label: 'Line spacing',
                      child: _Segmented<double>(
                        keyPrefix: 'sheet.lineHeight',
                        theme: theme,
                        values: readerLineHeightSteps,
                        selected: _nearest(
                          readerLineHeightSteps,
                          prefs.lineHeight,
                        ),
                        label: (v) => v.toString(),
                        onSelected: (v) => _set(prefs.copyWith(lineHeight: v)),
                      ),
                    ),
                  ),
                  const SizedBox(width: BkSpacing.s16),
                  Expanded(
                    child: _Labelled(
                      label: 'Margins',
                      child: _Segmented<double>(
                        keyPrefix: 'sheet.margin',
                        theme: theme,
                        values: readerMarginSteps,
                        selected: _nearest(readerMarginSteps, prefs.marginPt),
                        label: (v) => v.toStringAsFixed(0),
                        onSelected: (v) => _set(prefs.copyWith(marginPt: v)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: BkSpacing.s16),
            _themeRow(theme),
            const SizedBox(height: BkSpacing.s16),
            _Segmented<ReadingMode>(
              keyPrefix: 'sheet.mode',
              theme: theme,
              values: ReadingMode.values,
              selected: prefs.mode,
              label: (m) => m == ReadingMode.scroll ? 'Scroll' : 'Pages',
              onSelected: (m) => _set(prefs.copyWith(mode: m)),
            ),
            if (widget.actions.isNotEmpty) ...[
              const SizedBox(height: BkSpacing.s8),
              // Wraps to a second line on narrow screens.
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceAround,
                  children: [
                    for (final a in widget.actions)
                      _TextAction(theme: theme, action: a),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _fontRow(ReaderTheme theme) => ListView(
    key: const Key('sheet.fonts'),
    scrollDirection: Axis.horizontal,
    children: [
      for (final (i, f) in ReaderFonts.all.indexed) ...[
        if (i > 0) const SizedBox(width: BkSpacing.s20),
        Semantics(
          button: true,
          selected: f.id == prefs.fontId,
          key: f.id == prefs.fontId ? _selectedFont : null,
          child: GestureDetector(
            key: Key('sheet.font.${f.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _set(prefs.copyWith(fontId: f.id)),
            child: Center(
              child: Text(
                f.label,
                style: f.style(
                  size: 16,
                  lineHeight: 1.2,
                  color: f.id == prefs.fontId ? theme.text : theme.dim,
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _sizeControl(ReaderTheme theme) {
    final index = readerSizeSteps.indexOf(
      _nearest(readerSizeSteps, _dragSize ?? prefs.sizePt),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'T',
          style: BkText.title.copyWith(fontSize: 14, color: theme.text),
        ),
        SizedBox(
          width: 112,
          child: SliderTheme(
            data: SliderThemeData(
              trackHeight: 4,
              activeTrackColor: theme.accent,
              inactiveTrackColor: theme.dim,
              thumbColor: theme.accent,
              overlayColor: theme.accent.withValues(alpha: 0.12),
              activeTickMarkColor: theme.dim,
              inactiveTickMarkColor: theme.dim,
              tickMarkShape: const RoundSliderTickMarkShape(
                tickMarkRadius: 1.5,
              ),
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
            ),
            child: Slider(
              key: const Key('sheet.size'),
              value: index.toDouble(),
              max: readerSizeSteps.length - 1.0,
              divisions: readerSizeSteps.length - 1,
              semanticFormatterCallback: (v) =>
                  '${readerSizeSteps[v.round()].toStringAsFixed(0)} point',
              onChanged: (v) =>
                  setState(() => _dragSize = readerSizeSteps[v.round()]),
              onChangeEnd: (v) {
                setState(() => _dragSize = null);
                _set(prefs.copyWith(sizePt: readerSizeSteps[v.round()]));
              },
            ),
          ),
        ),
        Text(
          'T',
          style: BkText.title.copyWith(fontSize: 24, color: theme.text),
        ),
      ],
    );
  }

  Widget _themeRow(ReaderTheme current) => SizedBox(
    height: 40,
    child: Row(
      children: [
        for (final t in ReaderThemes.all) ...[
          Semantics(
            button: true,
            selected: t.id == current.id,
            label: '${t.name} theme',
            child: GestureDetector(
              key: Key('sheet.theme.${t.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _pickTheme(t),
              child: SizedBox.square(
                dimension: 48,
                child: Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.background,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: t.id == current.id ? current.text : current.dim,
                        width: t.id == current.id ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      'A',
                      style: BkText.label.copyWith(color: t.text),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

double _nearest(List<double> steps, double v) =>
    steps.reduce((a, b) => (a - v).abs() <= (b - v).abs() ? a : b);

class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label),
      const SizedBox(height: BkSpacing.s8),
      child,
    ],
  );
}

/// A segmented control: 40 high, radius 12, selected fill theme text α0.12.
class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    super.key,
    required this.keyPrefix,
    required this.theme,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final String keyPrefix;
  final ReaderTheme theme;
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Container(
      height: 40,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: theme.text.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          for (final v in values)
            Expanded(
              child: Semantics(
                button: true,
                selected: v == selected,
                child: GestureDetector(
                  key: Key('$keyPrefix.${label(v)}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(v),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      color: v == selected
                          ? theme.text.withValues(alpha: 0.12)
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        label(v),
                        style: BkText.label.copyWith(
                          color: v == selected ? theme.text : theme.dim,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The 40 dp sun/moon circle (48 dp hit area), fill theme text α0.12.
class _RoundToggle extends StatelessWidget {
  const _RoundToggle({
    super.key,
    required this.theme,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final ReaderTheme theme;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 48,
        child: Center(
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: theme.text.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: theme.text),
          ),
        ),
      ),
    ),
  );
}

class _TextAction extends StatelessWidget {
  const _TextAction({required this.theme, required this.action});

  final ReaderTheme theme;
  final ReaderSheetAction action;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      key: action.key,
      behavior: HitTestBehavior.opaque,
      onTap: action.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BkSpacing.s8,
          vertical: BkSpacing.s12,
        ),
        child: Text(
          action.label,
          style: BkText.label.copyWith(color: theme.text),
        ),
      ),
    ),
  );
}
