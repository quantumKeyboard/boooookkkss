import 'dart:ui';

/// Longest gap between the two clicks of a double-click (Windows' default).
const doubleClickTime = Duration(milliseconds: 500);

/// How far the second click may land from the first, logical pixels.
const doubleClickSlop = 4.0;

/// Recognises a mouse double-click from raw pointer-down events: two presses within [doubleClickTime] and
/// [doubleClickSlop] of each other. It is not a gesture recogniser, so it never holds a single click or a drag back.
final class DoubleClickDetector {
  Offset? _at;
  Duration? _time;

  /// Records a primary-button press at [position] at [time]; true when it completes a double-click. A press that does
  /// so is consumed: the third press of a triple-click starts a fresh pair.
  bool press(Offset position, Duration time) {
    final at = _at, before = _time;
    if (at != null &&
        before != null &&
        time - before <= doubleClickTime &&
        time >= before &&
        (position - at).distance <= doubleClickSlop) {
      reset();
      return true;
    }
    _at = position;
    _time = time;
    return false;
  }

  void reset() {
    _at = null;
    _time = null;
  }
}
