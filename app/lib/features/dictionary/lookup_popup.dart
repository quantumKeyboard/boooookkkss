import 'package:design_system/design_system.dart';
import 'package:dictionary/dictionary.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'dictionary_providers.dart';
import 'lookup_content.dart';
import 'lookup_controller.dart';

/// The Save to Vault row under an entry (T609).
typedef LookupSaveBuilder = Widget Function(
  BuildContext context,
  LookupController controller,
);

/// Widest popover, logical pixels.
const popoverWidth = 400.0;

/// Tallest popover, logical pixels (it scrolls inside).
const popoverMaxHeight = 460.0;

/// The popup of one lookup: it feeds a [LookupController] from the dictionary providers and shows
/// [LookupContent] in the reader theme's `surface`. [popover] gives the desktop card; otherwise the reader sheet.
class LookupPopup extends ConsumerStatefulWidget {
  const LookupPopup({
    super.key,
    required this.word,
    required this.theme,
    required this.popover,
    this.saveBar,
  });

  final String word;
  final ReaderTheme theme;
  final bool popover;
  final LookupSaveBuilder? saveBar;

  @override
  ConsumerState<LookupPopup> createState() => _LookupPopupState();
}

class _LookupPopupState extends ConsumerState<LookupPopup> {
  late final LookupController _controller;

  @override
  void initState() {
    super.initState();
    _controller = LookupController(
      word: widget.word,
      install: ref.read(dictionaryInstallProvider),
    );
    ref.listenManual<AsyncValue<Dictionary?>>(
      dictionaryProvider,
      (_, next) => _controller.attachDictionary(next.value),
      fireImmediately: true,
    );
    ref.listenManual<AsyncValue<DictionaryStatus>>(
      dictionaryStatusProvider,
      (_, next) => _controller.attachStatus(next.value),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final content = LookupContent(
      controller: _controller,
      theme: theme,
      saveBar: widget.saveBar,
    );
    if (widget.popover) {
      return Material(
        key: const Key('lookup.popover'),
        color: theme.surface,
        elevation: 8,
        shadowColor: BkColors.ink.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: popoverWidth,
            maxHeight: popoverMaxHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.all(BkSpacing.s20),
            child: content,
          ),
        ),
      );
    }
    return BottomSheetSurface(
      key: const Key('lookup.sheet'),
      color: theme.surface,
      padding: EdgeInsets.fromLTRB(
        BkSpacing.s24,
        BkSpacing.s24,
        BkSpacing.s24,
        BkSpacing.s16 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.6,
        ),
        child: content,
      ),
    );
  }
}

/// Opens the lookup for [word]: a card next to [anchor] (the word's rectangle in global coordinates) on desktop, the
/// reader sheet on a phone. Escape, a tap outside or a swipe down closes it. Completes when it is closed.
Future<void> showLookup(
  BuildContext context, {
  required String word,
  required ReaderTheme theme,
  required bool popover,
  Rect? anchor,
  LookupSaveBuilder? saveBar,
}) {
  if (!popover) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: BottomSheetSurface.scrim,
      builder: (_) => LookupPopup(
        word: word,
        theme: theme,
        popover: false,
        saveBar: saveBar,
      ),
    );
  }
  final reduce = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: reduce
        ? Duration.zero
        : const Duration(milliseconds: 120),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) => CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(
        autofocus: true,
        child: CustomSingleChildLayout(
          delegate: PopoverLayout(anchor),
          child: LookupPopup(
            word: word,
            theme: theme,
            popover: true,
            saveBar: saveBar,
          ),
        ),
      ),
    ),
  );
}

/// Puts the popover below [anchor] (above when there is no room below), centred on it and kept inside the window.
/// Without an anchor it is centred.
class PopoverLayout extends SingleChildLayoutDelegate {
  const PopoverLayout(this.anchor);

  final Rect? anchor;

  static const _margin = 16.0;
  static const _gap = 8.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(
        Size(
          (constraints.maxWidth - 2 * _margin).clamp(0, popoverWidth),
          (constraints.maxHeight - 2 * _margin).clamp(0, popoverMaxHeight),
        ),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final a = anchor;
    if (a == null) {
      return Offset(
        (size.width - childSize.width) / 2,
        (size.height - childSize.height) / 2,
      );
    }
    var left = a.center.dx - childSize.width / 2;
    left = left.clamp(_margin, size.width - childSize.width - _margin);
    final below = a.bottom + _gap;
    final top = below + childSize.height + _margin <= size.height
        ? below
        : (a.top - _gap - childSize.height).clamp(
            _margin,
            size.height - childSize.height - _margin,
          );
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(PopoverLayout old) => old.anchor != anchor;
}
