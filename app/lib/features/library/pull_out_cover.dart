import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The Library's pull-out (DESIGN §4.2, F-LIB-04): hover a cover with the mouse, or press and hold it, for
/// [holdDuration] and it lifts (`lifted` is true for the builder). Touch also gets a light haptic. Leaving or
/// releasing cancels; **dragging more than 16 dp after the pull opens the book**. A short tap or a click opens
/// it at any time. A vertical scroll that starts before the hold completes cancels the hold and is not a tap.
/// Letting go of a pulled cover without dragging (the long press) and a right click call [onMenu].
///
/// Pointer events are observed raw (never claimed), so the grid still scrolls normally.
class PullOutCover extends StatefulWidget {
  const PullOutCover({
    super.key,
    required this.builder,
    required this.onOpen,
    this.onMenu,
    this.holdDuration = const Duration(milliseconds: 1300),
  });

  final Widget Function(BuildContext context, bool lifted) builder;
  final VoidCallback onOpen;

  /// A right click (desktop), or a touch pull released in place.
  final VoidCallback? onMenu;
  final Duration holdDuration;

  /// How far a finger may move before the hold counts as a scroll, and how far a lifted cover is dragged
  /// to open.
  static const double touchSlop = 8;
  static const double dragToOpen = 16;

  @override
  State<PullOutCover> createState() => _PullOutCoverState();
}

class _PullOutCoverState extends State<PullOutCover> {
  Timer? _timer;
  var _lifted = false;

  /// The touch (or pen) pointer being followed, with where it went down.
  int? _pointer;
  Offset _origin = Offset.zero;
  var _moved = false;
  var _opened = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm(void Function() whenElapsed) {
    _timer?.cancel();
    _timer = Timer(widget.holdDuration, () {
      _timer = null;
      if (mounted) whenElapsed();
    });
  }

  void _disarm() {
    _timer?.cancel();
    _timer = null;
  }

  void _setLifted(bool value) {
    if (_lifted == value || !mounted) return;
    setState(() => _lifted = value);
  }

  // ---- mouse -------------------------------------------------------------------------------------------

  void _onEnter(PointerEnterEvent e) {
    if (e.kind != PointerDeviceKind.mouse) return;
    _arm(() => _setLifted(true));
  }

  void _onExit(PointerExitEvent e) {
    if (e.kind != PointerDeviceKind.mouse) return;
    _disarm();
    _setLifted(false);
  }

  // ---- raw pointers ------------------------------------------------------------------------------------

  void _onDown(PointerDownEvent e) {
    if (e.kind == PointerDeviceKind.mouse) {
      // A click: open (primary) or ask for the menu (secondary). Opening happens on release.
      _pointer = e.pointer;
      _origin = e.position;
      _moved = false;
      _opened = false;
      if ((e.buttons & kSecondaryMouseButton) != 0) {
        _disarm();
        widget.onMenu?.call();
        _pointer = null;
      }
      return;
    }
    if (_pointer != null) return; // one finger at a time
    _pointer = e.pointer;
    _origin = e.position;
    _moved = false;
    _opened = false;
    _arm(() {
      if (_pointer == null || _moved) return;
      _setLifted(true);
      HapticFeedback.lightImpact();
    });
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer != _pointer || e.kind == PointerDeviceKind.mouse) return;
    final distance = (e.position - _origin).distance;
    if (_lifted) {
      if (!_opened && distance > PullOutCover.dragToOpen) {
        _opened = true;
        widget.onOpen();
      }
    } else if (!_moved && distance > PullOutCover.touchSlop) {
      _moved = true; // a scroll
      _disarm();
    }
  }

  void _onUp(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _disarm();
    final wasLifted = _lifted;
    _setLifted(false);
    if (_opened) return;
    if (e.kind == PointerDeviceKind.mouse) {
      if (!_moved) widget.onOpen();
      return;
    }
    // A tap: released before the pull, without moving. A pull released in place is the long-press: the menu.
    if (wasLifted) {
      widget.onMenu?.call();
    } else if (!_moved) {
      widget.onOpen();
    }
  }

  void _onCancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _disarm();
    _setLifted(false);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      onTap: widget.onOpen,
      child: MouseRegion(
        onEnter: _onEnter,
        onExit: _onExit,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onDown,
          onPointerMove: _onMove,
          onPointerUp: _onUp,
          onPointerCancel: _onCancel,
          child: widget.builder(context, _lifted),
        ),
      ),
    );
  }
}
