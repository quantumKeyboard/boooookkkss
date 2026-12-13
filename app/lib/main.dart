import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'dev/engine_probe_screen.dart';

void main() {
  runApp(const BoooookkkssApp());
}

/// Placeholder root widget; the real shell arrives in ticket 206.
class BoooookkkssApp extends StatelessWidget {
  const BoooookkkssApp({super.key});

  /// The dev-only link to the engine probe on the placeholder home (not in release builds).
  static const engineProbeButtonKey = Key('home.engineProbe');

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'boooookkkss',
      home: const _PlaceholderHome(),
      routes: {
        // Dev-only tools, never in release builds.
        if (!kReleaseMode) engineProbeRoute: buildEngineProbeRoute,
      },
    );
  }
}

class _PlaceholderHome extends StatelessWidget {
  const _PlaceholderHome();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('boooookkkss'),
          if (!kReleaseMode)
            TextButton(
              key: BoooookkkssApp.engineProbeButtonKey,
              onPressed: () =>
                  Navigator.of(context).pushNamed(engineProbeRoute),
              child: const Text('Engine probe (dev)'),
            ),
        ],
      ),
    ),
  );
}
