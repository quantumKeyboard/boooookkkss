import 'package:boooookkkss/features/annotations/double_click.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ms = Duration(milliseconds: 1);
  const at = Offset(100, 100);

  test('two presses close in time and place are a double-click', () {
    final d = DoubleClickDetector();
    expect(d.press(at, ms * 1000), isFalse);
    expect(d.press(at + const Offset(3, 0), ms * 1300), isTrue);
  });

  test('too slow, or too far, is not', () {
    final d = DoubleClickDetector();
    d.press(at, Duration.zero);
    expect(d.press(at, doubleClickTime + ms), isFalse);
    d.reset();
    d.press(at, Duration.zero);
    expect(d.press(at + const Offset(5, 0), ms * 100), isFalse);
  });

  test('the boundary values count', () {
    final d = DoubleClickDetector();
    d.press(at, Duration.zero);
    expect(
      d.press(at + const Offset(doubleClickSlop, 0), doubleClickTime),
      isTrue,
    );
  });

  test('a double-click is consumed: the third press starts a new pair', () {
    final d = DoubleClickDetector();
    d.press(at, Duration.zero);
    expect(d.press(at, ms * 100), isTrue);
    expect(d.press(at, ms * 200), isFalse);
    expect(d.press(at, ms * 300), isTrue);
  });

  test('a press that is not slower than the one before it, going backwards in time, does not pair', () {
    final d = DoubleClickDetector();
    d.press(at, ms * 500);
    expect(d.press(at, ms * 100), isFalse);
  });

  test('reset forgets the first press', () {
    final d = DoubleClickDetector()..press(at, Duration.zero);
    d.reset();
    expect(d.press(at, ms * 50), isFalse);
  });
}
