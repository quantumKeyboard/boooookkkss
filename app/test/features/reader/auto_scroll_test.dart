import 'package:boooookkkss/features/reader/auto_scroll.dart';
import 'package:flutter_test/flutter_test.dart';

Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

void main() {
  const idle = AutoScrollState.stopped();

  group('start and stop', () {
    test('a new state is stopped at 1x and does not move', () {
      expect(idle.running, isFalse);
      expect(idle.multiplier, 1);
      expect(idle.velocity(s(5)), 0);
      expect(idle.stopped, isNull);
    });

    test('start runs at the chosen step and moves at once', () {
      final a = const AutoScrollState.stopped(step: 5).start(s(10));
      expect(a.running, isTrue);
      expect(a.velocity(s(10)), 2);
    });

    test('stop keeps the speed and says why', () {
      final a = idle.setStep(1).start(s(0)).stop(AutoScrollStop.user);
      expect(a.running, isFalse);
      expect(a.stopped, AutoScrollStop.user);
      expect(a.step, 1);
      expect(a.velocity(s(1)), 0);
    });

    test('start again clears the stop reason', () {
      final a = idle.start(s(0)).stop(AutoScrollStop.idle).start(s(60));
      expect(a.stopped, isNull);
      expect(a.running, isTrue);
    });
  });

  group('speed steps', () {
    test('there are seven, from 0.25x to 3x', () {
      expect(AutoScrollState.speedSteps, [0.25, 0.5, 0.75, 1, 1.5, 2, 3]);
      expect(AutoScrollState.speedSteps[AutoScrollState.defaultStep], 1);
    });

    test('faster and slower clamp at the ends', () {
      var a = idle;
      for (var i = 0; i < 10; i++) {
        a = a.faster();
      }
      expect(a.multiplier, 3);
      for (var i = 0; i < 10; i++) {
        a = a.slower();
      }
      expect(a.multiplier, 0.25);
    });

    test('a stored step outside the range is clamped', () {
      expect(const AutoScrollState.stopped(step: 99).multiplier, 3);
      expect(const AutoScrollState.stopped(step: -4).multiplier, 0.25);
    });

    test('changing speed while running does not pause it', () {
      final a = idle.start(s(0)).faster();
      expect(a.velocity(s(0)), 1.5);
    });
  });

  group('pause on input, resume 1.5 s after the last one', () {
    test(
      'touch down pauses at once and stays paused while the finger is down',
      () {
        final a = idle.start(s(0)).pointerDown(s(2));
        expect(a.velocity(s(2)), 0);
        expect(a.velocity(s(30)), 0, reason: 'still touching');
      },
    );

    test('release resumes after exactly the delay', () {
      final a = idle.start(s(0)).pointerDown(s(2)).pointerUp(s(4));
      expect(a.velocity(s(4)), 0);
      expect(a.velocity(s(5.49)), 0);
      expect(a.velocity(s(5.5)), 1);
    });

    test('a wheel tick or a key pauses for the delay', () {
      final a = idle.start(s(0)).nudge(s(10));
      expect(a.velocity(s(10)), 0);
      expect(a.velocity(s(11.4)), 0);
      expect(a.velocity(s(11.5)), 1);
    });

    test('another input inside the delay restarts it', () {
      final a = idle.start(s(0)).nudge(s(10)).nudge(s(11));
      expect(a.velocity(s(12.4)), 0);
      expect(a.velocity(s(12.5)), 1);
    });

    test('input while stopped changes nothing', () {
      expect(idle.pointerDown(s(1)).touching, isFalse);
      expect(idle.nudge(s(1)).resumeAt, isNull);
    });
  });

  group('hold while the chrome or a sheet is open', () {
    test('open pauses; close resumes after the delay', () {
      final a = idle.start(s(0)).setHeld(true, s(5));
      expect(a.velocity(s(5)), 0);
      expect(
        a.velocity(s(500)),
        0,
        reason: 'held, it does not resume by itself',
      );
      final b = a.setHeld(false, s(20));
      expect(b.velocity(s(20)), 0);
      expect(b.velocity(s(21.5)), 1);
    });

    test('held and touching: both must clear', () {
      var a = idle.start(s(0)).setHeld(true, s(1)).pointerDown(s(2));
      a = a.pointerUp(s(3)).setHeld(false, s(3));
      expect(a.velocity(s(4.4)), 0);
      expect(a.velocity(s(4.5)), 1);
    });

    test('setting the same hold twice is harmless', () {
      final a = idle.start(s(0)).setHeld(true, s(1)).setHeld(true, s(9));
      expect(a.lastInput, s(1));
    });
  });

  group('stops by itself', () {
    test('the end of the book stops it', () {
      final a = idle.start(s(0)).reachedEnd();
      expect(a.running, isFalse);
      expect(a.stopped, AutoScrollStop.endOfBook);
    });

    test('reaching the end while stopped keeps the earlier reason', () {
      final a = idle.start(s(0)).stop(AutoScrollStop.user).reachedEnd();
      expect(a.stopped, AutoScrollStop.user);
    });

    test('ten minutes without input stops it', () {
      final a = idle.start(s(0));
      expect(a.tick(s(599.9)).running, isTrue);
      final b = a.tick(s(600));
      expect(b.running, isFalse);
      expect(b.stopped, AutoScrollStop.idle);
    });

    test('an input restarts the ten minutes', () {
      final a = idle.start(s(0)).nudge(s(500));
      expect(a.tick(s(1000)).running, isTrue);
      expect(a.tick(s(1100)).stopped, AutoScrollStop.idle);
    });

    test('moving by itself is not input: a long run still stops', () {
      var a = idle.start(s(0));
      for (var t = 0.0; t < 700; t += 1) {
        a = a.tick(s(t));
      }
      expect(a.stopped, AutoScrollStop.idle);
    });

    test('opening a sheet counts as input, closing too', () {
      final a = idle.start(s(0)).setHeld(true, s(590)).setHeld(false, s(595));
      expect(a.tick(s(1000)).running, isTrue);
      expect(a.tick(s(1195)).running, isFalse);
    });

    test('tick does nothing while stopped', () {
      expect(idle.tick(s(10000)).stopped, isNull);
    });
  });

  test('pixels per second: one line every two seconds at 1x', () {
    expect(
      autoScrollPixelsPerSecond(multiplier: 1, fontSizePx: 20, lineHeight: 1.5),
      15,
    );
    expect(
      autoScrollPixelsPerSecond(multiplier: 3, fontSizePx: 20, lineHeight: 1.5),
      45,
    );
    expect(
      autoScrollPixelsPerSecond(
        multiplier: 0.25,
        fontSizePx: 16,
        lineHeight: 1.5,
      ),
      3,
    );
  });
}
