/// Shared press / hover / focus behaviour for tappable components.
library;

import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// Whether the OS asks for reduced motion.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// [d], or [Duration.zero] under "reduce motion".
Duration motionDuration(BuildContext context, Duration d) =>
    reduceMotion(context) ? Duration.zero : d;

/// What a [Pressable]'s builder is told.
final class PressState {
  const PressState({
    required this.pressed,
    required this.hovered,
    required this.focused,
    required this.enabled,
  });

  final bool pressed;
  final bool hovered;

  /// Keyboard focus (the desktop focus ring is drawn for this).
  final bool focused;
  final bool enabled;
}

/// A tappable area of at least [BkSizes.hitArea] in both directions around what [builder] draws.
/// Disabled when [onPressed] is null. Keyboard: Enter / Space activate.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.semanticLabel,
    this.minSize = const Size.square(BkSizes.hitArea),
  });

  final VoidCallback? onPressed;
  final Widget Function(BuildContext context, PressState state) builder;
  final String? semanticLabel;
  final Size minSize;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _pressed = false;
  var _hovered = false;
  var _focused = false;

  bool get _enabled => widget.onPressed != null;

  void _set({bool? pressed, bool? hovered, bool? focused}) => setState(() {
    _pressed = pressed ?? _pressed;
    _hovered = hovered ?? _hovered;
    _focused = focused ?? _focused;
  });

  @override
  Widget build(BuildContext context) {
    final state = PressState(
      pressed: _pressed && _enabled,
      hovered: _hovered && _enabled,
      focused: _focused && _enabled,
      enabled: _enabled,
    );
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: _enabled,
        mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowHoverHighlight: (v) => _set(hovered: v),
        onShowFocusHighlight: (v) => _set(focused: v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => _set(pressed: true) : null,
          onTapUp: _enabled ? (_) => _set(pressed: false) : null,
          onTapCancel: _enabled ? () => _set(pressed: false) : null,
          onTap: widget.onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: widget.minSize.width,
              minHeight: widget.minSize.height,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: widget.builder(context, state),
            ),
          ),
        ),
      ),
    );
  }
}
