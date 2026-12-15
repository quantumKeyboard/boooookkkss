import 'package:boooookkkss/features/reader/reader_tap.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ReaderTapAction tap(
    double x, {
    PointerDeviceKind kind = PointerDeviceKind.touch,
    bool hasSelection = false,
    bool shiftHeld = false,
    bool onAnnotation = false,
    bool onVocabWord = false,
  }) => readerTapAction(
    kind: kind,
    x: x,
    width: 300,
    hasSelection: hasSelection,
    shiftHeld: shiftHeld,
    onAnnotation: onAnnotation,
    onVocabWord: onVocabWord,
  );

  test('the thirds: left = previous, middle = chrome, right = next', () {
    expect(tap(10), ReaderTapAction.previousPage);
    expect(tap(100), ReaderTapAction.previousPage); // the edge belongs left
    expect(tap(150), ReaderTapAction.toggleChrome);
    expect(tap(200), ReaderTapAction.nextPage); // the edge belongs right
    expect(tap(290), ReaderTapAction.nextPage);
  });

  test('a selection wins over everything and a tap clears it', () {
    expect(tap(10, hasSelection: true), ReaderTapAction.clearSelection);
    expect(tap(290, hasSelection: true), ReaderTapAction.clearSelection);
    expect(
      tap(10, hasSelection: true, onAnnotation: true, onVocabWord: true),
      ReaderTapAction.clearSelection,
    );
  });

  test('Shift extends a selection only when there is one', () {
    expect(
      tap(10, hasSelection: true, shiftHeld: true),
      ReaderTapAction.extendSelection,
    );
    expect(tap(10, shiftHeld: true), ReaderTapAction.previousPage);
  });

  test('a highlight beats a vocabulary word beats the thirds', () {
    expect(
      tap(290, onAnnotation: true, onVocabWord: true),
      ReaderTapAction.openAnnotation,
    );
    expect(tap(290, onVocabWord: true), ReaderTapAction.lookupWord);
    expect(tap(150, onAnnotation: true), ReaderTapAction.openAnnotation);
  });

  test('touch and stylus keep the thirds', () {
    for (final kind in [
      PointerDeviceKind.touch,
      PointerDeviceKind.stylus,
      PointerDeviceKind.trackpad,
    ]) {
      expect(tap(290, kind: kind), ReaderTapAction.nextPage);
      expect(tap(10, kind: kind), ReaderTapAction.previousPage);
    }
  });

  test('a left click toggles the chrome in the middle and does nothing at the sides (T717)', () {
    const mouse = PointerDeviceKind.mouse;
    expect(tap(150, kind: mouse), ReaderTapAction.toggleChrome);
    for (final x in [0.0, 10.0, 100.0, 200.0, 290.0, 299.0]) {
      expect(tap(x, kind: mouse), ReaderTapAction.none);
    }
  });

  test('a mouse click still clears selections and opens highlights', () {
    const mouse = PointerDeviceKind.mouse;
    expect(
      tap(290, kind: mouse, hasSelection: true),
      ReaderTapAction.clearSelection,
    );
    expect(
      tap(290, kind: mouse, onAnnotation: true),
      ReaderTapAction.openAnnotation,
    );
    expect(tap(10, kind: mouse, onVocabWord: true), ReaderTapAction.lookupWord);
  });

  test('right click = next, Shift+right = previous, Back/Forward buttons', () {
    expect(
      readerMouseButtonAction(buttons: kSecondaryButton),
      ReaderTapAction.nextPage,
    );
    expect(
      readerMouseButtonAction(buttons: kSecondaryButton, shiftHeld: true),
      ReaderTapAction.previousPage,
    );
    expect(
      readerMouseButtonAction(buttons: kBackMouseButton),
      ReaderTapAction.previousPage,
    );
    expect(
      readerMouseButtonAction(buttons: kForwardMouseButton),
      ReaderTapAction.nextPage,
    );
    expect(readerMouseButtonAction(buttons: kPrimaryButton), isNull);
    expect(readerMouseButtonAction(buttons: kMiddleMouseButton), isNull);
  });
}
