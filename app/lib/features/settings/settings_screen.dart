import 'package:flutter/widgets.dart';

import '../../shell/placeholder_screen.dart';

/// Placeholder until its phase builds it.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const PlaceholderScreen(title: 'Settings', canGoBack: true);
}
