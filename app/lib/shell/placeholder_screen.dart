import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'screen_top_bar.dart';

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
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ScreenTopBar(
            title: title,
            showSettingsGear: showSettingsGear,
            canGoBack: canGoBack,
          ),
          ?below,
        ],
      ),
    );
  }
}
