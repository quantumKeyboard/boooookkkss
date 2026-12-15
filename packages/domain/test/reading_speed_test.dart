import 'package:domain/domain.dart';
import 'package:test/test.dart';

var n = 0;
ReadingSession s(
  String book, {
  int active = 120,
  int chars = 2400,
  int day = 1,
  bool deleted = false,
}) => ReadingSession(
  id: 's${n++}',
  bookId: book,
  deviceId: 'd',
  startedAt: DateTime.utc(2026, 12, day),
  endedAt: DateTime.utc(2026, 12, day, 0, 5),
  activeSeconds: active,
  charsRead: chars,
  deleted: deleted,
);

void main() {
  test('book scope when its sessions total at least 10 minutes', () {
    final sp = estimateSpeed(
      bookId: 'a',
      sessions: [
        for (var i = 0; i < 5; i++) s('a', day: i + 1),
        s('b', chars: 100),
      ],
    )!;
    expect(sp.scope, SpeedScope.book);
    expect(sp.sessions, 5);
    expect(sp.charsPerSecond, closeTo(20, 1e-9)); // 12,000 chars / 600 s
  });

  test('falls back to all books when the book has too little', () {
    final sp = estimateSpeed(
      bookId: 'a',
      sessions: [
        s('a'),
        for (var i = 0; i < 5; i++) s('b', day: i + 2, chars: 1200),
      ],
    )!;
    expect(sp.scope, SpeedScope.global);
    expect(sp.sessions, 6);
    expect(sp.charsPerSecond, closeTo((2400 + 5 * 1200) / 720, 1e-9));
  });

  test('null below the minimum everywhere', () {
    expect(estimateSpeed(bookId: 'a', sessions: const []), isNull);
    expect(estimateSpeed(bookId: 'a', sessions: [s('a'), s('b')]), isNull);
  });

  test('short, empty and deleted sessions do not qualify', () {
    final noise = [
      for (var i = 0; i < 10; i++) s('a', active: 59, day: i + 1),
      for (var i = 0; i < 10; i++) s('a', chars: 0, day: i + 1),
      for (var i = 0; i < 10; i++) s('a', deleted: true, day: i + 1),
    ];
    expect(estimateSpeed(bookId: 'a', sessions: noise), isNull);
  });

  test('only the last 10 sessions of the book count (rolling)', () {
    final old = [for (var i = 0; i < 5; i++) s('a', day: i + 1, chars: 12000)];
    final recent = [
      for (var i = 0; i < 10; i++) s('a', day: i + 10, chars: 1200),
    ];
    final sp = estimateSpeed(bookId: 'a', sessions: [...old, ...recent])!;
    expect(sp.sessions, 10);
    expect(sp.charsPerSecond, closeTo(10, 1e-9));
  });

  test('a very fast session cannot dominate the ratio', () {
    // charsRead is clamped to 60 c/s upstream; the sum/sum ratio keeps one session proportional to its time.
    final sp = estimateSpeed(
      bookId: 'a',
      sessions: [
        for (var i = 0; i < 9; i++) s('a', day: i + 1, chars: 1200), // 10 c/s
        s('a', day: 20, chars: 7200), // 60 c/s
      ],
    )!;
    expect(sp.charsPerSecond, closeTo((9 * 1200 + 7200) / 1200, 1e-9));
  });

  group('remainingTime', () {
    const sp = ReadingSpeed(
      charsPerSecond: 10,
      sessions: 3,
      scope: SpeedScope.book,
    );
    test('null without a speed', () {
      expect(remainingTime(remainingChars: 100, speed: null), isNull);
    });
    test('zero for nothing left', () {
      expect(remainingTime(remainingChars: 0, speed: sp), Duration.zero);
      expect(remainingTime(remainingChars: -5, speed: sp), Duration.zero);
    });
    test('rounds up to whole minutes', () {
      expect(
        remainingTime(remainingChars: 10, speed: sp),
        const Duration(minutes: 1),
      ); // 1 s
      expect(
        remainingTime(remainingChars: 590, speed: sp),
        const Duration(minutes: 1),
      ); // 59 s
      expect(
        remainingTime(remainingChars: 610, speed: sp),
        const Duration(minutes: 2),
      ); // 61 s
      expect(
        remainingTime(remainingChars: 180000, speed: sp),
        const Duration(hours: 5),
      );
    });
  });
}
