import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart'
    show kBackMouseButton, kForwardMouseButton, kSecondaryButton;

/// What a primary tap on the reader does (T716). A pure function so every case is a table row in a test.
enum ReaderTapAction {
  extendSelection,
  clearSelection,
  openAnnotation,
  lookupWord,
  toggleChrome,
  none,
  previousPage,
  nextPage,
}

/// The first rule that applies wins: Shift+tap extends a selection, any tap clears one, a tap on a highlight opens it,
/// a tap on a vocabulary underline looks it up, else the thirds of the width: middle = chrome. The side thirds turn pages for
/// touch / stylus (left = previous, right = next); a **mouse** turns pages with the right button instead
/// ([readerMouseButtonAction]), so its side thirds do nothing (a click there must not move the page under a
/// double-click that is about to look a word up). [x] is the tap's x inside [width].
ReaderTapAction readerTapAction({
  required PointerDeviceKind kind,
  required double x,
  required double width,
  bool hasSelection = false,
  bool shiftHeld = false,
  bool onAnnotation = false,
  bool onVocabWord = false,
}) {
  if (hasSelection && shiftHeld) return ReaderTapAction.extendSelection;
  if (hasSelection) return ReaderTapAction.clearSelection;
  if (onAnnotation) return ReaderTapAction.openAnnotation;
  if (onVocabWord) return ReaderTapAction.lookupWord;
  final third = width / 3;
  if (x > third && x < 2 * third) return ReaderTapAction.toggleChrome;
  if (kind == PointerDeviceKind.mouse) return ReaderTapAction.none;
  return x >= 2 * third
      ? ReaderTapAction.nextPage
      : ReaderTapAction.previousPage;
}

/// What a non-primary mouse button does: right click = next page, Shift+right click = previous page, the Back and
/// Forward buttons = previous / next page. Anything else does nothing (null).
ReaderTapAction? readerMouseButtonAction({
  required int buttons,
  bool shiftHeld = false,
}) {
  if (buttons == kSecondaryButton) {
    return shiftHeld ? ReaderTapAction.previousPage : ReaderTapAction.nextPage;
  }
  if (buttons == kBackMouseButton) return ReaderTapAction.previousPage;
  if (buttons == kForwardMouseButton) return ReaderTapAction.nextPage;
  return null;
}
