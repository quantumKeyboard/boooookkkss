import 'package:flutter/widgets.dart';

import '../../shell/placeholder_screen.dart';

/// Placeholder until its phase builds it.
class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key});

  @override
  Widget build(BuildContext context) => const PlaceholderScreen(
    title: 'Library',
    showSettingsGear: false, // Settings is in the `…` menu here (Phase 4).
  );
}
