import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// The answer of a confirm sheet; [option] is the state of its checkbox.
typedef ConfirmResult = ({bool option});

/// Asks before something that is not trivially undoable is deleted (T723): a bottom sheet on a phone, a centred card on
/// wider windows. Null when cancelled. [optionLabel] adds an unchecked checkbox ("Also delete its notes").
Future<ConfirmResult?> showConfirmSheet(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  String? optionLabel,
}) {
  Widget content(BuildContext c) => _ConfirmBody(
    title: title,
    body: body,
    confirmLabel: confirmLabel,
    optionLabel: optionLabel,
  );
  if (MediaQuery.sizeOf(context).width >= 600) {
    return showDialog<ConfirmResult>(
      context: context,
      barrierColor: BottomSheetSurface.scrim,
      builder: (c) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Material(
            type: MaterialType.transparency,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: BkColors.surface,
                borderRadius: BorderRadius.circular(BkRadii.card),
                border: Border.all(color: BkColors.line),
              ),
              child: Padding(
                padding: const EdgeInsets.all(BkSpacing.s24),
                child: content(c),
              ),
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<ConfirmResult>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: BkColors.surface.withValues(alpha: 0),
    barrierColor: BottomSheetSurface.scrim,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (c) => BottomSheetSurface(child: content(c)),
  );
}

class _ConfirmBody extends StatefulWidget {
  const _ConfirmBody({
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.optionLabel,
  });

  final String title;
  final String body;
  final String confirmLabel;
  final String? optionLabel;

  @override
  State<_ConfirmBody> createState() => _ConfirmBodyState();
}

class _ConfirmBodyState extends State<_ConfirmBody> {
  var _option = false;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        widget.title,
        key: const Key('confirm.title'),
        style: BkText.title.copyWith(color: BkColors.textHi),
      ),
      const SizedBox(height: BkSpacing.s8),
      Text(
        widget.body,
        key: const Key('confirm.body'),
        style: BkText.body.copyWith(color: BkColors.textLo),
      ),
      if (widget.optionLabel != null) ...[
        const SizedBox(height: BkSpacing.s16),
        Pressable(
          semanticLabel: widget.optionLabel,
          onPressed: () => setState(() => _option = !_option),
          builder: (context, state) => Row(
            key: const Key('confirm.option'),
            children: [
              Icon(
                _option ? Icons.check_box : Icons.check_box_outline_blank,
                size: 24,
                color: _option ? BkColors.tealLight : BkColors.textLo,
              ),
              const SizedBox(width: BkSpacing.s12),
              Expanded(
                child: Text(
                  widget.optionLabel!,
                  style: BkText.body.copyWith(color: BkColors.textHi),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: BkSpacing.s24),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Pressable(
            semanticLabel: 'Cancel',
            onPressed: () => Navigator.of(context).pop(),
            builder: (context, state) => Padding(
              key: const Key('confirm.cancel'),
              padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s16),
              child: Text(
                'Cancel',
                style: BkText.body.copyWith(
                  fontWeight: FontWeight.w700,
                  color: BkColors.textLo,
                ),
              ),
            ),
          ),
          const SizedBox(width: BkSpacing.s8),
          Pressable(
            semanticLabel: widget.confirmLabel,
            onPressed: () => Navigator.of(context).pop((option: _option)),
            builder: (context, state) => Container(
              key: const Key('confirm.ok'),
              padding: const EdgeInsets.symmetric(
                horizontal: BkSpacing.s20,
                vertical: BkSpacing.s12,
              ),
              decoration: BoxDecoration(
                color: BkColors.tealDeep,
                borderRadius: BorderRadius.circular(BkRadii.button),
                border: Border.all(color: BkColors.teal),
              ),
              child: Text(
                widget.confirmLabel,
                style: BkText.body.copyWith(
                  fontWeight: FontWeight.w700,
                  color: BkColors.textHi,
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );
}
