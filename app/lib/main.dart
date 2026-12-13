import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'dev/engine_probe_screen.dart';

void main() {
  runApp(const BoooookkkssApp());
}

/// Placeholder root widget; the real shell arrives in ticket 206.
class BoooookkkssApp extends StatelessWidget {
  const BoooookkkssApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'boooookkkss',
      home: const Scaffold(body: Center(child: Text('boooookkkss'))),
      routes: {
        // Dev-only tools, never in release builds.
        if (!kReleaseMode) engineProbeRoute: buildEngineProbeRoute,
      },
    );
  }
}
