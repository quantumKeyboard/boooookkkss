import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shell/form_factor.dart';
import '../../shell/screen_top_bar.dart';
import '../stats/daily_goal.dart' show DailyGoalSetting;
import 'dictionary_settings.dart';
import 'reading_settings.dart';

/// Settings (VISUAL_SPEC §5.10): a top bar with back, then grouped lists: Dictionary and Reading.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(formFactorProvider) == FormFactor.phone;
    final gutter = phone ? BkSpacing.phoneGutter : 0.0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ScreenTopBar(title: 'Settings', canGoBack: true),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, bottom + 24),
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SectionCaps(
                        'Dictionary',
                        padding: EdgeInsets.only(
                          top: BkSpacing.s16,
                          bottom: BkSpacing.s12,
                        ),
                      ),
                      DictionarySettingsGroup(),
                      SectionCaps(
                        'Reading',
                        padding: EdgeInsets.only(
                          top: BkSpacing.s20,
                          bottom: BkSpacing.s12,
                        ),
                      ),
                      ReadingSettingsGroup(),
                      SectionCaps(
                        'Stats',
                        padding: EdgeInsets.only(
                          top: BkSpacing.s20,
                          bottom: BkSpacing.s12,
                        ),
                      ),
                      DailyGoalSetting(),
                    ],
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
