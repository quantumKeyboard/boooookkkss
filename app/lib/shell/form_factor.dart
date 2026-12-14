/// The one place that decides phone vs desktop layout (app/CLAUDE.md): platform + width, nothing else.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum FormFactor {
  /// Floating tab bar + search button + sheets (Android phones).
  phone,

  /// Sidebar + side panels (Windows, and Android tablets / foldables).
  desktop,
}

/// Android windows at least this wide use the desktop layout (VISUAL_SPEC §5.11).
const double desktopMinWidth = 840;

/// Windows and other desktop platforms are always [FormFactor.desktop], whatever the width (the
/// sidebar is fixed, there is no rail). Android and iOS are [FormFactor.phone] below
/// [desktopMinWidth] and [FormFactor.desktop] from there.
FormFactor formFactorFor(TargetPlatform platform, double width) {
  switch (platform) {
    case TargetPlatform.windows:
    case TargetPlatform.linux:
    case TargetPlatform.macOS:
      return FormFactor.desktop;
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.fuchsia:
      return width >= desktopMinWidth ? FormFactor.desktop : FormFactor.phone;
  }
}

/// The current form factor. Provided by [FormFactorScope]; reading it elsewhere is an error.
final formFactorProvider = Provider<FormFactor>(
  (ref) => throw StateError('No FormFactorScope above this widget.'),
);

/// Overrides [formFactorProvider] from the window width and the platform. Put it below the
/// `MaterialApp` (its `builder`) so `MediaQuery` and `Theme` are available.
class FormFactorScope extends StatelessWidget {
  const FormFactorScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final factor = formFactorFor(
      Theme.of(context).platform,
      MediaQuery.sizeOf(context).width,
    );
    return ProviderScope(
      overrides: [formFactorProvider.overrideWithValue(factor)],
      child: child,
    );
  }
}
