import 'package:boooookkkss/features/library/pull_out_cover.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<MethodCall> haptics;
  var opens = 0;
  var menus = 0;
  bool? lifted;

  setUp(() {
    haptics = [];
    opens = 0;
    menus = 0;
    lifted = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') haptics.add(call);
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool disableAnimations = false,
    Widget? sibling,
  }) => tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Center(
          child: SizedBox(
            width: 100,
            height: 150,
            child: PullOutCover(
              onOpen: () => opens++,
              onMenu: () => menus++,
              builder: (context, l) {
                lifted = l;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    ),
  );

  const hold = Duration(milliseconds: 1300);

  group('mouse', () {
    testWidgets('hovering for 1.3 s lifts; leaving lowers', (tester) async {
      await pump(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(0, 0));
      await mouse.moveTo(tester.getCenter(find.byType(PullOutCover)));
      await tester.pump(const Duration(milliseconds: 1200));
      expect(lifted, isFalse);
      await tester.pump(const Duration(milliseconds: 150));
      expect(lifted, isTrue);
      await mouse.moveTo(const Offset(0, 0));
      await tester.pump();
      expect(lifted, isFalse);
      expect(haptics, isEmpty, reason: 'no haptic for a mouse');
    });

    testWidgets('leaving early resets the timer', (tester) async {
      await pump(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(0, 0));
      final inside = tester.getCenter(find.byType(PullOutCover));
      await mouse.moveTo(inside);
      await tester.pump(const Duration(milliseconds: 1000));
      await mouse.moveTo(const Offset(0, 0));
      await tester.pump(const Duration(milliseconds: 500));
      await mouse.moveTo(inside);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(lifted, isFalse, reason: 'the clock restarted on re-entry');
      await tester.pump(const Duration(milliseconds: 400));
      expect(lifted, isTrue);
    });

    testWidgets('a click opens; a right click asks for the menu', (
      tester,
    ) async {
      await pump(tester);
      final c = tester.getCenter(find.byType(PullOutCover));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: c);
      await mouse.down(c);
      await mouse.up();
      expect(opens, 1);
      await mouse.removePointer();
      final right = await tester.startGesture(
        c,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await right.up();
      expect(opens, 1);
      expect(menus, 1);
    });
  });

  group('touch', () {
    testWidgets(
      'holding 1.3 s lifts with a light haptic; letting go asks for the menu',
      (tester) async {
        await pump(tester);
        final g = await tester.startGesture(
          tester.getCenter(find.byType(PullOutCover)),
        );
        await tester.pump(const Duration(milliseconds: 1200));
        expect(lifted, isFalse);
        expect(haptics, isEmpty);
        await tester.pump(const Duration(milliseconds: 150));
        expect(lifted, isTrue);
        expect(haptics.single.arguments, 'HapticFeedbackType.lightImpact');
        await g.up();
        await tester.pump();
        expect(lifted, isFalse, reason: 'release lowers it');
        expect(opens, 0, reason: 'a pull released in place does not open');
        expect(menus, 1, reason: 'it is the long press: the menu');
      },
    );

    testWidgets('releasing before the hold is a tap', (tester) async {
      await pump(tester);
      final g = await tester.startGesture(
        tester.getCenter(find.byType(PullOutCover)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await g.up();
      await tester.pump(hold);
      expect(opens, 1);
      expect(lifted, isFalse);
      expect(haptics, isEmpty);
    });

    testWidgets('dragging after the pull opens the book', (tester) async {
      await pump(tester);
      final g = await tester.startGesture(
        tester.getCenter(find.byType(PullOutCover)),
      );
      await tester.pump(hold);
      expect(lifted, isTrue);
      await g.moveBy(const Offset(0, -10));
      expect(opens, 0, reason: 'under 16 dp');
      await g.moveBy(const Offset(0, -12));
      expect(opens, 1);
      await g.up();
      await tester.pump();
      expect(opens, 1, reason: 'once');
      expect(menus, 0, reason: 'a drag is not a long press');
      expect(lifted, isFalse);
    });

    testWidgets('moving before the hold completes is a scroll: cancels', (
      tester,
    ) async {
      await pump(tester);
      final g = await tester.startGesture(
        tester.getCenter(find.byType(PullOutCover)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await g.moveBy(const Offset(0, -30));
      await tester.pump(hold);
      expect(lifted, isFalse);
      expect(haptics, isEmpty);
      await g.up();
      expect(opens, 0, reason: 'a scroll is not a tap');
    });

    testWidgets('a cancelled pointer cancels the hold', (tester) async {
      await pump(tester);
      final g = await tester.startGesture(
        tester.getCenter(find.byType(PullOutCover)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await g.cancel();
      await tester.pump(hold);
      expect(lifted, isFalse);
      expect(opens, 0);
    });
  });

  testWidgets('disposing during the hold leaves no timer behind', (
    tester,
  ) async {
    await pump(tester);
    await tester.startGesture(tester.getCenter(find.byType(PullOutCover)));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox());
    // flutter_test fails the test if a timer is still pending.
    await tester.pump(hold);
    expect(haptics, isEmpty);
  });

  testWidgets('a custom hold duration is respected', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            width: 100,
            height: 150,
            child: PullOutCover(
              holdDuration: const Duration(milliseconds: 200),
              onOpen: () {},
              builder: (context, l) {
                lifted = l;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );
    await tester.startGesture(tester.getCenter(find.byType(PullOutCover)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(lifted, isTrue);
  });

  testWidgets('semantics: a button that opens', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    final node = tester.getSemantics(find.byType(PullOutCover));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    handle.dispose();
  });
}
