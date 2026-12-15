import 'dart:ui' show PointerDeviceKind;

/// What a primary tap on the reader does (T716). A pure function so every case is a table row in a test.
enum ReaderTapAction {
  extendSelection,
  clearSelection,
  openAnnotation,
  lookupWord,
  toggleChrome,
  previousPage,
  nextPage,
}

/// The first rule that applies wins: Shift+tap extends a selection, any tap clears one, a tap on a highlight opens it,
/// a tap on a vocabulary underline looks it up, else the thirds of the width: left = previous page, middle = chrome,
/// right = next page. [x] is the tap's x inside [width].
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
  return x >= 2 * third
      ? ReaderTapAction.nextPage
      : ReaderTapAction.previousPage;
}
