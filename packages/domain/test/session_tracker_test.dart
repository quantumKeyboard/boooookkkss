import 'package:domain/domain.dart';
import 'package:test/test.dart';

final t0 = DateTime.utc(2026, 12, 15, 21, 0);
DateTime at(int seconds) => t0.add(Duration(seconds: seconds));

SessionTracker tracker({
  SessionTrackerConfig config = const SessionTrackerConfig(),
}) => SessionTracker(
  sessionId: 's1',
  bookId: 'b1',
  deviceId: 'd1',
  now: t0,
  config: config,
);

void main() {
  test('creation counts as input: 60 s later the row has 60 s', () {
    final t = tracker();
    final row = t.snapshot(at(60))!;
    expect(row.id, 's1');
    expect(row.bookId, 'b1');
    expect(row.deviceId, 'd1');
    expect(row.startedAt, t0);
    expect(row.activeSeconds, 60);
    expect(row.endedAt, at(60));
  });

  test('continuous input: every second counts', () {
    final t = tracker();
    for (var s = 1; s <= 600; s += 30) {
      t.input(at(s));
    }
    expect(t.snapshot(at(601))!.activeSeconds, 601);
    expect(t.ended, isFalse);
  });

  test('a 100 s page then input: 100 s credited', () {
    final t = tracker()..input(at(100));
    expect(t.snapshot(at(100))!.activeSeconds, 100);
  });

  test(
    'idle > 120 s pauses: a 5 min gap credits exactly 120 s, then resumes',
    () {
      final t = tracker()..input(at(10)); // 10 s so far
      t.input(at(310)); // 300 s gap -> 120 s
      expect(t.snapshot(at(310))!.activeSeconds, 130);
      expect(t.snapshot(at(310))!.endedAt, at(130)); // the last credited moment
      t.input(at(340)); // resumed: 30 s more
      expect(t.snapshot(at(340))!.activeSeconds, 160);
      expect(t.ended, isFalse);
    },
  );

  test(
    'a snapshot while idle shows the paused timer and endedAt at the limit',
    () {
      final t = tracker()..input(at(30));
      final row = t.snapshot(at(1000))!;
      expect(row.activeSeconds, 30 + 120);
      expect(row.endedAt, at(30 + 120));
    },
  );

  test('snapshot does not change the state and is idempotent', () {
    final t = tracker()..input(at(20));
    final a = t.snapshot(at(50));
    expect(t.snapshot(at(50)), a);
    expect(t.snapshot(at(50)), a);
    t.input(at(60));
    expect(t.snapshot(at(60))!.activeSeconds, 60);
  });

  test('background stops the timer; a short absence continues the session', () {
    final t = tracker()..input(at(20));
    t.background(at(30)); // 30 s so far
    t.foreground(at(40)); // 10 s away: not credited
    expect(t.ended, isFalse);
    expect(t.snapshot(at(70))!.activeSeconds, 30 + 30);
  });

  test('background credits at most the idle limit after the last input', () {
    final t = tracker()..input(at(10));
    t.background(at(500)); // idle ran out at 130
    expect(t.snapshot(at(500))!.activeSeconds, 130);
    expect(t.snapshot(at(500))!.endedAt, at(130));
  });

  test('a snapshot taken while backgrounded does not credit more', () {
    final t = tracker()..background(at(40));
    expect(t.snapshot(at(900))!.activeSeconds, 40);
    expect(t.snapshot(at(900))!.endedAt, at(40));
  });

  test('back after 40 min: the session ended; its row stays as it was', () {
    final t = tracker()..input(at(10));
    t.background(at(20));
    t.foreground(at(40 * 60));
    expect(t.ended, isTrue);
    final row = t.snapshot(at(40 * 60))!;
    expect(row.activeSeconds, 20);
    expect(row.endedAt, at(20));
    // Later events change nothing.
    t.input(at(40 * 60 + 5));
    expect(t.snapshot(at(50 * 60)), row);
  });

  test(
    'input after 31 min of silence ends the session with 120 s credited',
    () {
      final t = tracker()..input(at(10));
      t.input(at(10 + 31 * 60));
      expect(t.ended, isTrue);
      final row = t.close(at(10 + 31 * 60))!;
      expect(row.activeSeconds, 130);
      expect(row.endedAt, at(130));
    },
  );

  test('exactly 30 min of silence ends it; just under does not', () {
    final a = tracker()..input(at(30 * 60 - 1));
    expect(a.ended, isFalse);
    final b = tracker()..input(at(30 * 60));
    expect(b.ended, isTrue);
  });

  test('under 5 s of active time is dropped', () {
    final t = tracker();
    expect(t.snapshot(at(4)), isNull);
    expect(t.close(at(4)), isNull);
    expect(t.snapshot(at(5)), isNotNull);
  });

  test('a short session closed by leaving is kept from 5 s', () {
    final t = tracker()..input(at(7));
    expect(t.close(at(7))!.activeSeconds, 7);
  });

  test('many inputs inside one second do not add time', () {
    final t = tracker();
    for (var i = 0; i < 50; i++) {
      t.input(t0.add(Duration(milliseconds: 10 * i)));
    }
    expect(t.snapshot(at(6))!.activeSeconds, 6);
  });

  test('events out of order are clamped, never negative', () {
    final t = tracker()..input(at(60));
    t.input(at(30));
    expect(t.snapshot(at(60))!.activeSeconds, 60);
  });

  test('crossing midnight is one row that keeps its start', () {
    final late = DateTime.utc(2026, 12, 15, 23, 50);
    final t = SessionTracker(
      sessionId: 's',
      bookId: 'b',
      deviceId: 'd',
      now: late,
    );
    for (var m = 1; m <= 25; m++) {
      t.input(late.add(Duration(minutes: m)));
    }
    final row = t.snapshot(late.add(const Duration(minutes: 25)))!;
    expect(row.startedAt, late);
    expect(row.endedAt.day, 16);
    expect(row.activeSeconds, 25 * 60);
  });

  test('position counts as input only when it changes', () {
    final t = tracker();
    final a = Anchor(bookId: 'b1', chapter: 0, offset: 5);
    t.position(a, at(10));
    t.position(a, at(100)); // same spot: not input
    // 100 s since the input at 10 s: still inside the limit, so 100 s.
    expect(t.snapshot(at(100))!.activeSeconds, 100);
    t.position(a, at(300)); // same spot again, no input
    expect(t.snapshot(at(300))!.activeSeconds, 10 + 120);
  });

  test('custom config', () {
    final t = tracker(
      config: const SessionTrackerConfig(idle: Duration(seconds: 30)),
    );
    expect(t.snapshot(at(100))!.activeSeconds, 30);
  });
}
