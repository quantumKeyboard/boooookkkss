import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auto_scroll.dart';

/// A monotonic clock for auto-scroll's rules. Tests override it with a clock they move together with `pump`.
final autoScrollNowProvider = Provider<Duration Function()>((ref) {
  final watch = Stopwatch()..start();
  return () => watch.elapsed;
});

/// The auto-scroll of one open book (T734): an [AutoScrollState] plus the clock, and the pointer bookkeeping that the
/// pure state leaves to its owner (several fingers down count as one hold until the last one lifts).
final autoScrollProvider = NotifierProvider.autoDispose
    .family<AutoScrollController, AutoScrollState, String>(
      AutoScrollController.new,
    );

class AutoScrollController extends Notifier<AutoScrollState> {
  AutoScrollController(this.bookId);

  final String bookId;
  late Duration Function() _now;
  var _pointers = 0;

  @override
  AutoScrollState build() {
    _now = ref.read(autoScrollNowProvider);
    return const AutoScrollState.stopped();
  }

  Duration get now => _now();

  void start() {
    _pointers = 0;
    state = state.start(now);
  }

  void stop([AutoScrollStop why = AutoScrollStop.user]) {
    if (state.running) state = state.stop(why);
  }

  void toggle() => state.running ? stop() : start();

  void faster() => state = state.faster();

  void slower() => state = state.slower();

  void setStep(int step) => state = state.setStep(step);

  /// A pointer went down in the reader.
  void pointerDown() {
    if (!state.running) return;
    _pointers++;
    state = state.pointerDown(now);
  }

  /// A pointer came up or was cancelled; scrolling resumes 1.5 s after the last one.
  void pointerUp() {
    if (!state.running) return;
    if (_pointers > 0) _pointers--;
    if (_pointers == 0) state = state.pointerUp(now);
  }

  /// A wheel tick or a key.
  void nudge() {
    if (state.running) state = state.nudge(now);
  }

  /// The chrome, a sheet or a selection is open ([held]) or closed.
  void setHeld(bool held) {
    if (state.running || state.held != held) {
      state = state.setHeld(held, now);
    }
  }

  /// Applies the time rules (the ten-minute stop); the view calls it every frame while running.
  void tick() {
    final next = state.tick(now);
    if (!identical(next, state)) state = next;
  }

  /// The view reached the end of the content.
  void reachedEnd() {
    if (state.running) state = state.reachedEnd();
  }
}
