import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/reader_shortcuts.dart';

/// The **Reading** group of Settings (T721): the keyboard and mouse shortcuts of the reader, in a `surface` card.
class ReadingSettingsGroup extends StatelessWidget {
  const ReadingSettingsGroup({super.key});

  static const shortcutsKey = Key('settings.reading.shortcuts');

  @override
  Widget build(BuildContext context) => Container(
    key: shortcutsKey,
    width: double.infinity,
    padding: const EdgeInsets.symmetric(
      horizontal: BkSpacing.s16,
      vertical: BkSpacing.s12,
    ),
    decoration: BoxDecoration(
      color: BkColors.surface,
      borderRadius: BorderRadius.circular(BkRadii.card),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Shortcuts',
          style: BkText.body.copyWith(
            fontWeight: FontWeight.w600,
            color: BkColors.textHi,
          ),
        ),
        const SizedBox(height: BkSpacing.s8),
        for (final s in readerShortcuts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: BkSpacing.s4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 150,
                  child: Text(
                    s.keys,
                    style: BkText.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      color: BkColors.textHi,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    s.does,
                    style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
