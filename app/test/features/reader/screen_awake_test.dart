import 'package:boooookkkss/features/reader/auto_scroll.dart';
import 'package:boooookkkss/features/reader/auto_scroll_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Awake implements ScreenAwake {
  final calls = <bool>[];

  @override
  Future<void> hold(bool on) async => calls.add(on);
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late _Awake awake;
  late ProviderContainer c;
  late AutoScrollController control;

  setUp(() {
    awake = _Awake();
    c = ProviderContainer(
      overrides: [screenAwakeProvider.overrideWithValue(awake)],
    );
    // Keep it alive like a reader does.
    c.listen(autoScrollProvider('b'), (_, _) {});
    control = c.read(autoScrollProvider('b').notifier);
  });

  tearDown(() => c.dispose());

  test('on at start, off at stop', () {
    expect(awake.calls, isEmpty);
    control.start();
    expect(awake.calls, [true]);
    control.stop();
    expect(awake.calls, [true, false]);
  });

  test(
    'pausing for a touch keeps the screen on; changes of speed do not call',
    () {
      control.start();
      control.pointerDown();
      control.pointerUp();
      control.faster();
      control.setHeld(true);
      control.setHeld(false);
      expect(awake.calls, [true]);
    },
  );

  test(
    'off when the end of the book stops it, and when the idle stop does',
    () {
      control.start();
      control.reachedEnd();
      expect(awake.calls, [true, false]);
      control.start();
      control.stop(AutoScrollStop.idle);
      expect(awake.calls, [true, false, true, false]);
    },
  );

  test('off while the app is in the background, on again in front', () {
    control.start();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(awake.calls, [true, false]);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(awake.calls, [true, false, true]);
  });

  test('closing the reader releases it', () {
    control.start();
    c.dispose();
    expect(awake.calls, [true, false]);
    // tearDown disposes again: harmless.
    c = ProviderContainer();
  });

  test('stopping when it never started calls nothing', () {
    control.stop();
    expect(awake.calls, isEmpty);
  });
}
