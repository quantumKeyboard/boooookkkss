import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'destinations.dart';
import 'form_factor.dart';

/// A screen that is only a title until its phase builds it. Draws the top bar of VISUAL_SPEC §5.1:
/// on a phone the title with a Settings gear (or a back button on Settings and Search); on desktop
/// just the title (Settings lives in the sidebar).
class PlaceholderScreen extends ConsumerWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    this.showSettingsGear = true,
    this.canGoBack = false,
    this.below,
  });

  final String title;

  /// Phone only: the gear at the top right.
  final bool showSettingsGear;

  /// Phone only: a back button instead (Settings, Search).
  final bool canGoBack;

  /// Extra content under the title (dev links).
  final Widget? below;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(formFactorProvider) == FormFactor.phone;
    final titleText = Text(
      title.toUpperCase(),
      style: BkText.display.copyWith(color: BkColors.textHi),
    );
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (phone)
            SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: BkSpacing.phoneGutter,
                ),
                child: Row(
                  children: [
                    if (canGoBack) ...[
                      RoundIconButton(
                        icon: Icons.arrow_back,
                        semanticLabel: 'Back',
                        onPressed: () => context.go(AppDestination.home.path),
                      ),
                      const SizedBox(width: BkSpacing.s12),
                    ],
                    Expanded(child: titleText),
                    if (showSettingsGear && !canGoBack)
                      RoundIconButton(
                        icon: Icons.settings_outlined,
                        semanticLabel: 'Settings',
                        onPressed: () => context.go(AppRoutes.settings),
                      ),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: BkSpacing.s16),
              child: titleText,
            ),
          ?below,
        ],
      ),
    );
  }
}
