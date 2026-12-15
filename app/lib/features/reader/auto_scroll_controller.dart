import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'reader_providers.dart' show appDatabaseProvider;

import 'auto_scroll.dart';

/// A monotonic clock for auto-scroll's rules. Tests override it with a clock they move together with `pump`.
final autoScrollNowProvider = Provider<Duration Function()>((ref) {
  final watch = Stopwatch()..start();
  return () => watch.elapsed;
});

/// The auto-scroll of one open book (T734): an [AutoScrollState] plus the clock, and the pointer bookkeeping that the
/// pure state leaves to its owner (several fingers down count as one hold until the last one lifts).
/// Keeps the screen on while auto-scroll runs (T736). Replaced in tests; the real one is `wakelock_plus`, which holds
/// the Android window flag and the Windows execution state.
abstract interface class ScreenAwake {
  /// Turns "keep the screen awake" on or off. Never throws: a failure only means the screen may sleep.
  Future<void> hold(bool on);
}

final class WakelockScreenAwake implements ScreenAwake {
  const WakelockScreenAwake();

  @override
  Future<void> hold(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } on Object {
      // No platform support (a test host, an unusual device): the screen may sleep, nothing else.
    }
  }
}

final screenAwakeProvider = Provider<ScreenAwake>(
  (ref) => const WakelockScreenAwake(),
);

/// The settings key of the speed step (a plain app constant: not part of `ReaderPrefs`, which is a FINAL contract).
const autoScrollSettingsKey = 'reader.autoScroll';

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
    unawaited(_load());
    final awake = ref.read(screenAwakeProvider);
    // The screen stays on while it runs and the app is in front; every other moment (stop, end of the book, a
    // background app, closing the reader) lets it sleep again.
    void apply() {
      final want = state.running && !_background;
      if (want != _awakeHeld) {
        _awakeHeld = want;
        unawaited(awake.hold(want));
      }
    }

    listenSelf((_, _) => apply());
    final lifecycle = AppLifecycleListener(
      onStateChange: (s) {
        _background = s != AppLifecycleState.resumed;
        apply();
      },
    );
    ref.onDispose(() {
      lifecycle.dispose();
      if (_awakeHeld) {
        _awakeHeld = false;
        unawaited(awake.hold(false));
      }
    });
    return const AutoScrollState.stopped();
  }

  var _background = false;
  var _awakeHeld = false;

  var _touched = false;

  /// The speed the owner last chose (shared by every book).
  Future<void> _load() async {
    try {
      final db = await ref.read(appDatabaseProvider.future);
      final saved = await db.settings.get(autoScrollSettingsKey);
      final step = int.tryParse(saved ?? '');
      if (step != null && !_touched && ref.mounted) state = state.setStep(step);
    } on Object {
      // No database (a widget test) or an unreadable value: the default speed.
    }
  }

  void _save() {
    _touched = true;
    unawaited(() async {
      try {
        final db = await ref.read(appDatabaseProvider.future);
        await db.settings.put(autoScrollSettingsKey, '${state.step}');
      } on Object {
        // The speed is a convenience; a failed save is not worth an error.
      }
    }());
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

  void faster() {
    state = state.faster();
    _save();
  }

  void slower() {
    state = state.slower();
    _save();
  }

  void setStep(int step) {
    state = state.setStep(step);
    _save();
  }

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
