import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// The note editor: the quoted text, a multi-line field, Cancel and Save. Pops the note's text on Save (an empty
/// string clears the note), null on Cancel.
class NoteSheet extends StatefulWidget {
  const NoteSheet({
    super.key,
    required this.theme,
    required this.quote,
    this.initial,
  });

  final ReaderTheme theme;

  /// The highlighted text, shown above the field (shortened).
  final String quote;
  final String? initial;

  @override
  State<NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<NoteSheet> {
  late final _text = TextEditingController(text: widget.initial ?? '');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    Widget button(String key, String label, VoidCallback onTap) => TextButton(
      key: Key(key),
      onPressed: onTap,
      child: Text(label, style: BkText.label.copyWith(color: theme.text)),
    );
    return BottomSheetSurface(
      color: theme.surface,
      padding: EdgeInsets.fromLTRB(
        BkSpacing.s24,
        BkSpacing.s24,
        BkSpacing.s24,
        BkSpacing.s8 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(left: BkSpacing.s12),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: theme.dim, width: 2)),
            ),
            child: Text(
              widget.quote,
              key: const Key('note.quote'),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: BkText.bodySmall.copyWith(color: theme.dim),
            ),
          ),
          const SizedBox(height: BkSpacing.s16),
          TextField(
            key: const Key('note.field'),
            controller: _text,
            autofocus: true,
            minLines: 3,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            style: BkText.body.copyWith(color: theme.text),
            cursorColor: theme.text,
            decoration: InputDecoration(
              hintText: 'Write a note',
              hintStyle: BkText.body.copyWith(color: theme.dim),
              filled: true,
              fillColor: theme.text.withValues(alpha: 0.08),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: BkSpacing.s8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              button(
                'note.cancel',
                'Cancel',
                () => Navigator.of(context).pop(),
              ),
              button(
                'note.save',
                'Save',
                () => Navigator.of(context).pop(_text.text),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
