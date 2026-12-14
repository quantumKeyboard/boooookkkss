import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'library_providers.dart';

/// Android has no folder watcher: when the app comes back to the foreground the library rescans its roots
/// (re-mirroring SAF trees first). At most once per [minGap].
class ResumeRescan extends ConsumerStatefulWidget {
  const ResumeRescan({
    super.key,
    required this.child,
    this.minGap = const Duration(seconds: 30),
    this.enabled,
  });

  final Widget child;
  final Duration minGap;

  /// Defaults to Android only.
  final bool? enabled;

  @override
  ConsumerState<ResumeRescan> createState() => _ResumeRescanState();
}

class _ResumeRescanState extends ConsumerState<ResumeRescan>
    with WidgetsBindingObserver {
  DateTime? _last;

  bool get _enabled =>
      widget.enabled ?? defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _last = DateTime.now(); // the startup scan covers the first frame
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_enabled) return;
    final now = DateTime.now();
    if (_last != null && now.difference(_last!) < widget.minGap) return;
    _last = now;
    ref
        .read(libraryActionsProvider)
        .rescanAll()
        .then(
          (_) {},
          onError: (Object e) {
            debugPrint('library: rescan on resume failed: $e');
          },
        );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
