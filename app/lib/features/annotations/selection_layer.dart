import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'double_click.dart';
import 'selection.dart';

/// The selection gestures over the reading view: a mouse drags to select; a touch long-presses a word and drags
/// to extend it. Pointers that go down start loading the page text under them.
class SelectionGestures extends ConsumerStatefulWidget {
  const SelectionGestures({
    super.key,
    required this.bookId,
    required this.pages,
    required this.child,
    this.onLookup,
  });

  final String bookId;
  final PageRegistry pages;
  final Widget child;

  /// A mouse double-click on a word: the word is selected and this is called with it.
  final void Function(ReaderSelection word)? onLookup;

  @override
  ConsumerState<SelectionGestures> createState() => _SelectionGesturesState();
}

class _SelectionGesturesState extends ConsumerState<SelectionGestures> {
  Anchor? _base;
  ({Anchor start, Anchor end})? _word;
  final _clicks = DoubleClickDetector();

  /// The pointer whose press completed a double-click, and where; it opens the lookup when it is released in place.
  int? _doublePointer;
  Offset? _doubleAt;

  ReaderSelectionNotifier get _selection =>
      ref.read(readerSelectionProvider(widget.bookId).notifier);

  void _dragStart(DragStartDetails d) {
    _base = widget.pages.caretAtGlobal(d.globalPosition, widget.bookId);
  }

  void _dragUpdate(DragUpdateDetails d) {
    final caret = widget.pages.caretAtGlobal(d.globalPosition, widget.bookId);
    if (caret == null) return;
    final base = _base;
    if (base == null) {
      _base = caret;
      return;
    }
    _selection.set(ReaderSelection.between(base, caret));
  }

  void _longPressStart(LongPressStartDetails d) {
    final word = widget.pages.wordAtGlobal(d.globalPosition, widget.bookId);
    _word = word;
    if (word == null) return;
    HapticFeedback.selectionClick();
    _selection.set(
      ReaderSelection(start: word.start, end: word.end, touch: true),
    );
  }

  void _longPressMove(LongPressMoveUpdateDetails d) {
    final word = _word;
    final caret = widget.pages.caretAtGlobal(d.globalPosition, widget.bookId);
    if (word == null || caret == null) return;
    final sel = caret.compareTo(word.start) < 0
        ? ReaderSelection.between(caret, word.end, touch: true)
        : ReaderSelection.between(
            word.start,
            caret.compareTo(word.end) > 0 ? caret : word.end,
            touch: true,
          );
    _selection.set(sel);
  }

  void _pointerDown(PointerDownEvent e) {
    widget.pages.prefetch(e.position);
    _doublePointer = null;
    if (e.kind != PointerDeviceKind.mouse || e.buttons != kPrimaryButton) {
      _clicks.reset();
      return;
    }
    if (_clicks.press(e.position, e.timeStamp)) {
      _doublePointer = e.pointer;
      _doubleAt = e.position;
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    final at = _doubleAt;
    if (e.pointer == _doublePointer &&
        at != null &&
        (e.position - at).distance > kTouchSlop) {
      _doublePointer = null; // it became a drag
    }
  }

  void _pointerUp(PointerUpEvent e) {
    if (e.pointer != _doublePointer) return;
    _doublePointer = null;
    final word = widget.pages.wordAtGlobal(e.position, widget.bookId);
    if (word == null) return;
    // After this event is handled, so the reader's own tap handling (which clears a selection) has run.
    scheduleMicrotask(() {
      if (!mounted) return;
      final sel = ReaderSelection(start: word.start, end: word.end);
      _selection.set(sel);
      widget.onLookup?.call(sel);
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _pointerDown,
    onPointerMove: _pointerMove,
    onPointerUp: _pointerUp,
    onPointerCancel: (_) => _doublePointer = null,
    child: RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        PanGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<PanGestureRecognizer>(
              () => PanGestureRecognizer(
                supportedDevices: const {PointerDeviceKind.mouse},
              )..dragStartBehavior = DragStartBehavior.down,
              (r) => r
                ..onStart = _dragStart
                ..onUpdate = _dragUpdate,
            ),
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                supportedDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.stylus,
                  PointerDeviceKind.invertedStylus,
                },
              ),
              (r) => r
                ..onLongPressStart = _longPressStart
                ..onLongPressMoveUpdate = _longPressMove,
            ),
      },
      child: widget.child,
    ),
  );
}

/// The two handles of a touch selection, drawn over the reading view. [repaint] ticks when the pages move
/// (scrolling), so the handles follow the text.
class SelectionHandles extends ConsumerStatefulWidget {
  const SelectionHandles({
    super.key,
    required this.bookId,
    required this.pages,
    required this.theme,
    required this.repaint,
  });

  final String bookId;
  final PageRegistry pages;
  final ReaderTheme theme;
  final Listenable repaint;

  /// Handle diameter, logical pixels.
  static const size = 20.0;

  @override
  ConsumerState<SelectionHandles> createState() => _SelectionHandlesState();
}

class _SelectionHandlesState extends ConsumerState<SelectionHandles> {
  @override
  void initState() {
    super.initState();
    widget.repaint.addListener(_moved);
  }

  @override
  void didUpdateWidget(SelectionHandles old) {
    super.didUpdateWidget(old);
    if (!identical(old.repaint, widget.repaint)) {
      old.repaint.removeListener(_moved);
      widget.repaint.addListener(_moved);
    }
  }

  @override
  void dispose() {
    widget.repaint.removeListener(_moved);
    super.dispose();
  }

  void _moved() {
    if (mounted) setState(() {});
  }

  /// Drags the [start] or end handle to [global] (the finger sits below the line: aim above it).
  void _drag(ReaderSelection sel, bool start, Offset global) {
    final caret = widget.pages.caretAtGlobal(
      global - const Offset(0, SelectionHandles.size),
      widget.bookId,
    );
    if (caret == null) return;
    final next = start
        ? ReaderSelection.between(caret, sel.end, touch: true)
        : ReaderSelection.between(sel.start, caret, touch: true);
    if (next != null) {
      ref.read(readerSelectionProvider(widget.bookId).notifier).set(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sel = ref.watch(readerSelectionProvider(widget.bookId));
    if (sel == null || !sel.touch) return const SizedBox.shrink();
    final boxes = widget.pages.globalBoxes(sel.start, sel.end);
    final me = context.findRenderObject();
    if (boxes.isEmpty || me is! RenderBox || !me.hasSize) {
      // Positions are known after the first layout.
      WidgetsBinding.instance.addPostFrameCallback((_) => _moved());
      return const SizedBox.expand();
    }
    final a = me.globalToLocal(boxes.first.bottomLeft);
    final b = me.globalToLocal(boxes.last.bottomRight);
    Widget handle(Offset at, bool start) => Positioned(
      left: at.dx - SelectionHandles.size / 2,
      top: at.dy,
      child: GestureDetector(
        key: Key(start ? 'selection.handle.start' : 'selection.handle.end'),
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) => _drag(sel, start, d.globalPosition),
        child: Container(
          width: SelectionHandles.size,
          height: SelectionHandles.size,
          decoration: BoxDecoration(
            color: widget.theme.text,
            borderRadius: BorderRadius.only(
              topLeft: start ? Radius.zero : const Radius.circular(10),
              topRight: start ? const Radius.circular(10) : Radius.zero,
              bottomLeft: const Radius.circular(10),
              bottomRight: const Radius.circular(10),
            ),
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [handle(a, true), handle(b, false)],
    );
  }
}

/// Counts how often the pages moved, for overlays that follow them (selection handles, toolbar). A tick that arrives
/// mid-frame (a scroll view correcting its position during layout after a relayout) is delivered after the frame, so
/// a listener may always call setState.
final class PagesMoved extends ValueNotifier<int> {
  PagesMoved() : super(0);

  bool _pending = false;

  void tick() {
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase != SchedulerPhase.persistentCallbacks &&
        phase != SchedulerPhase.midFrameMicrotasks) {
      value++;
      return;
    }
    if (_pending) return;
    _pending = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      value++;
    });
  }
}
