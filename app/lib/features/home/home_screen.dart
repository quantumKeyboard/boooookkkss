import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../dev/engine_probe_screen.dart';
import '../../shell/placeholder_screen.dart';

/// Placeholder until Phase 4 builds Home.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// The dev-only link to the engine probe (not in release builds).
  static const engineProbeButtonKey = Key('home.engineProbe');

  @override
  Widget build(BuildContext context) => PlaceholderScreen(
    title: 'Home',
    below: kReleaseMode
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextButton(
              key: engineProbeButtonKey,
              onPressed: () => context.push(engineProbeRoute),
              child: const Text('Engine probe (dev)'),
            ),
          ),
  );
}
