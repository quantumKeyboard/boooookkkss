import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/annotations/auto_sync.dart';
import 'features/library/resume_rescan.dart';
import 'shell/form_factor.dart';
import 'shell/router.dart';

export 'features/home/home_screen.dart' show HomeScreen;

void main() {
  runApp(const BoooookkkssApp());
}

/// The app: dark chrome theme, the adaptive shell and its routes.
class BoooookkkssApp extends StatefulWidget {
  const BoooookkkssApp({
    super.key,
    this.overrides = const [],
    this.initialLocation = '/',
  });

  /// Riverpod overrides (tests).
  final List<Override> overrides;
  final String initialLocation;

  @override
  State<BoooookkkssApp> createState() => _BoooookkkssAppState();
}

class _BoooookkkssAppState extends State<BoooookkkssApp> {
  late final GoRouter _router = createRouter(
    initialLocation: widget.initialLocation,
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: widget.overrides,
      child: MaterialApp.router(
        title: 'boooookkkss',
        debugShowCheckedModeBanner: false,
        theme: BkTheme.dark(),
        routerConfig: _router,
        builder: (context, child) => ResumeRescan(
          child: AutoSyncHost(child: FormFactorScope(child: child!)),
        ),
      ),
    );
  }
}
