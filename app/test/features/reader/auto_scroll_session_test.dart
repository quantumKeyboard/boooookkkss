import 'package:boooookkkss/features/reader/auto_scroll.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

/// Auto-scroll and the session timer (T737, plan Q6): auto-scroll's movement is a changed anchor, which the tracker
/// counts as input; the 10-minute stop of [AutoScrollState] is what bounds that credit.
void main() {
  final t0 = DateTime.utc(2026, 12, 1, 20);
  Anchor at(int offset) => Anchor(bookId: 'b', chapter: 0, offset: offset);

  /// Runs auto-scroll for [minutes] minutes with no input at all, reporting a new anchor every second while it
  /// moves, and returns the saved row [afterMinutes] minutes after the start.
  ReadingSession? run({required int minutes, required int afterMinutes}) {
    final tracker = SessionTracker(
      sessionId: 's',
      bookId: 'b',
      deviceId: 'd',
      now: t0,
    );
    var auto = const AutoScrollState.stopped().start(Duration.zero);
    for (var s = 1; s <= minutes * 60; s++) {
      auto = auto.tick(Duration(seconds: s));
      if (!auto.running) break;
      tracker.position(at(s), t0.add(Duration(seconds: s)));
    }
    return tracker.snapshot(t0.add(Duration(minutes: afterMinutes)));
  }

  test('a forgotten auto-scroll is credited ten minutes plus the idle limit, no more', () {
    final row = run(minutes: 90, afterMinutes: 120)!;
    // Moving for 600 s counts; then no input: the tracker's own 120 s idle limit, then nothing.
    expect(row.activeSeconds, 600 + idleLimitSeconds - 1);
    expect(row.activeSeconds, lessThan(60 * 15));
  });

  test('an input every few minutes keeps it (and the credit) going', () {
    final tracker = SessionTracker(
      sessionId: 's',
      bookId: 'b',
      deviceId: 'd',
      now: t0,
    );
    var auto = const AutoScrollState.stopped().start(Duration.zero);
    for (var s = 1; s <= 30 * 60; s++) {
      if (s % 300 == 0) auto = auto.nudge(Duration(seconds: s));
      auto = auto.tick(Duration(seconds: s));
      expect(auto.running, isTrue, reason: 'second $s');
      tracker.position(at(s), t0.add(Duration(seconds: s)));
    }
    final row = tracker.snapshot(t0.add(const Duration(minutes: 30)))!;
    expect(row.activeSeconds, greaterThan(29 * 60));
  });

  test('stopping it ends the credit after the idle limit', () {
    final row = run(minutes: 5, afterMinutes: 60);
    // Five minutes of movement, then it stopped (nothing reported): the idle limit runs out and credit ends.
    expect(row!.activeSeconds, 300 + idleLimitSeconds);
  });
}
