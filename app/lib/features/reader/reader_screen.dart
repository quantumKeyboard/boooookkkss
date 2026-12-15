import 'dart:async';
import 'dart:ui' as ui;

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart'
    show
        PointerDownEvent,
        PointerDeviceKind,
        kBackMouseButton,
        kForwardMouseButton,
        kSecondaryButton;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader_ffi/reader_ffi.dart';

import '../annotations/annotation_actions.dart';
import '../annotations/annotation_providers.dart';
import '../annotations/annotation_verifier.dart';
import '../annotations/annotations_sheet.dart';
import '../annotations/export_footer.dart';
import '../annotations/note_sheet.dart';
import '../annotations/selection.dart';
import '../annotations/selection_toolbar.dart';
import '../annotations/selection_layer.dart';
import '../dictionary/lookup_popup.dart';
import '../dictionary/save_bar.dart';
import '../dictionary/vocab_saver.dart';
import '../../shell/form_factor.dart';
import '../stats/chapter_lengths_scanner.dart';
import '../stats/session_recorder.dart';
import '../stats/stats_format.dart';
import '../stats/stats_providers.dart';
import 'reader_controller.dart';
import 'jump_back_chip.dart';
import '../common/pending_deletes.dart';
import '../common/undo_banner.dart';
import '../annotations/annotation_delete.dart';
import 'auto_scroll_controller.dart';
import 'auto_scroll_hud.dart';
import 'reader_header.dart';
import 'reader_sheet.dart';
import 'search_sheet.dart';
import 'toc_sheet.dart';
import 'reader_providers.dart';
import 'reader_style.dart';
import 'reader_tap.dart';
import 'paged_reader_view.dart';
import 'scroll_reader_view.dart';
import 'supported_formats.dart';

/// The reader's route: full screen, outside the shell.
const readerRoutePattern = '/read/:bookId';
String readerRoute(String bookId) => '/read/$bookId';

/// Opens the reader on [bookId].
void openReader(BuildContext context, String bookId) =>
    context.push(readerRoute(bookId));

/// A book opened for reading: its record and its engine document (closed when no longer watched).
final class OpenedBook {
  const OpenedBook(this.book, this.doc);

  final Book book;
  final BookDocument doc;
}

final openedBookProvider = FutureProvider.autoDispose
    .family<OpenedBook, String>((ref, bookId) async {
      final db = await ref.watch(appDatabaseProvider.future);
      final engine = await ref.watch(readerEngineProvider.future);
      final book = await db.books.byId(bookId);
      final path = await db.books.localPath(bookId);
      if (book == null || path == null) {
        throw StateError('No book with id $bookId on this device');
      }
      final doc = await engine.open(path);
      ref.onDispose(doc.close);
      return OpenedBook(book, doc);
    });

/// The reading screen.
class ReaderScreen extends ConsumerWidget {
  const ReaderScreen({super.key, required this.bookId});

  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reader = ref.watch(readerControllerProvider(bookId));
    final theme = reader.value?.prefs.theme ?? ReaderThemes.defaultTheme;
    return Scaffold(
      backgroundColor: theme.background,
      body: switch (reader) {
        AsyncData(:final value) => ReaderBody(bookId: bookId, state: value),
        AsyncError(:final error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(BkSpacing.s24),
            child: Text(
              error is UnsupportedFormatException
                  ? '${error.format.name.toUpperCase()} books are not supported.'
                  : 'This book could not be opened.\n$error',
              textAlign: TextAlign.center,
              style: BkText.body.copyWith(color: theme.text),
            ),
          ),
        ),
        _ => const SizedBox.expand(),
      },
    );
  }
}

/// What keyboard and edge-tap navigation asks of the current reading view.
abstract interface class ReaderNavigation {
  /// Forward (`forward`) or back by about one screen.
  void page({required bool forward});

  /// Forward or back by a small step (arrow keys).
  void step({required bool forward});

  /// Whether this view can scroll by itself (auto-scroll, T734). The scroll view can; the paged view cannot yet.
  bool get canAutoScroll;
}

/// The open book: the reading view under the header band, the chrome, and the reader's keys.
class ReaderBody extends ConsumerStatefulWidget {
  const ReaderBody({super.key, required this.bookId, required this.state});

  final String bookId;
  final ReaderState state;

  @override
  ConsumerState<ReaderBody> createState() => _ReaderBodyState();
}

class _ReaderBodyState extends ConsumerState<ReaderBody> {
  final _view = GlobalKey();

  /// The pages on screen, for selection.
  final _pages = PageRegistry();

  /// Ticks when the pages move, so selection handles follow them.
  final _pagesMoved = PagesMoved();

  ReaderSelection? get _selection =>
      ref.read(readerSelectionProvider(widget.bookId));

  void _clearSelection() =>
      ref.read(readerSelectionProvider(widget.bookId).notifier).clear();

  AnnotationActions? get _annotationActions {
    final db = ref.read(appDatabaseProvider).value;
    if (db == null) return null;
    return AnnotationActions(repo: db.annotations, doc: widget.state.doc);
  }

  late final ToolbarActions _toolbarActions = (
    color: (sel, existing, color) async {
      final actions = _annotationActions;
      if (actions == null) return;
      _clearSelection();
      if (existing != null) {
        await actions.recolor(existing, color);
      } else {
        await actions.highlight(sel.start, sel.end, color);
      }
    },
    note: (sel, existing) => unawaited(_editNote(sel, existing)),
    copy: (sel) => unawaited(_copy(sel)),
    lookup: (sel) => unawaited(_lookup(sel)),
    delete: (existing) async {
      _clearSelection();
      final db = ref.read(appDatabaseProvider).value;
      if (db == null) return;
      deleteAnnotationWithUndo(context, ref, existing, db.annotations);
    },
  );

  /// Opens the dictionary for the one word in [sel] (a double-click or the toolbar's Look up): a popover next to the
  /// word on desktop, the reader sheet on a phone. The selection goes when the popup closes.
  var _lookupOpen = false;

  Future<void> _lookup(ReaderSelection sel) async {
    final word = _pages.singleWord(sel.start, sel.end);
    if (word == null || !mounted) return;
    ui.Rect? anchor;
    for (final b in _pages.globalBoxes(sel.start, sel.end)) {
      anchor = anchor == null ? b : anchor.expandToInclude(b);
    }
    final desktop =
        formFactorFor(
          Theme.of(context).platform,
          MediaQuery.sizeOf(context).width,
        ) ==
        FormFactor.desktop;
    final repo = ref.read(appDatabaseProvider).value?.vocab;
    final theme = widget.state.prefs.theme;
    final saver = repo == null
        ? null
        : VocabSaver(repo: repo, doc: widget.state.doc);
    // The word stays selected, but its toolbar (colours, Note, Copy) is out of the way while the meaning is open.
    setState(() => _lookupOpen = true);
    try {
      await showLookup(
        context,
        word: word,
        theme: theme,
        popover: desktop,
        anchor: anchor,
        saveBar: saver == null
            ? null
            : (context, controller) => LookupSaveBar(
                controller: controller,
                theme: theme,
                saver: saver,
                bookId: widget.bookId,
                word: word,
                start: sel.start,
                end: sel.end,
              ),
      );
    } finally {
      if (mounted) setState(() => _lookupOpen = false);
    }
    if (mounted) _clearSelection();
  }

  Future<void> _copy(ReaderSelection sel) async {
    final text = await rangeText(widget.state.doc, sel.start, sel.end);
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _clearSelection();
  }

  /// Opens the note editor for [sel]: a new highlight with a note, or [existing]'s note (a blank note clears it).
  Future<void> _editNote(ReaderSelection sel, Annotation? existing) async {
    final actions = _annotationActions;
    if (actions == null) return;
    final quote =
        existing?.range.quote ??
        await rangeText(widget.state.doc, sel.start, sel.end);
    if (!mounted) return;
    final theme = widget.state.prefs.theme;
    final note = await showReaderSheet<String>(
      context,
      theme,
      NoteSheet(theme: theme, quote: quote, initial: existing?.note),
    );
    if (note == null || !mounted) return;
    _clearSelection();
    if (existing != null) {
      await actions.setNote(existing, note);
    } else if (note.trim().isNotEmpty) {
      await actions.highlight(
        sel.start,
        sel.end,
        HighlightColor.yellow,
        note: note,
      );
    }
  }

  /// Shift-click: moves the nearer end of [sel] to the caret at [global].
  void _extendSelection(ReaderSelection sel, Offset global) {
    final caret = _pages.caretAtGlobal(global, widget.bookId);
    if (caret == null) return;
    final next = caret.compareTo(sel.start) < 0
        ? ReaderSelection.between(caret, sel.end, touch: sel.touch)
        : ReaderSelection.between(sel.start, caret, touch: sel.touch);
    if (next != null) {
      ref.read(readerSelectionProvider(widget.bookId).notifier).set(next);
    }
  }

  @override
  void dispose() {
    _chipTimer?.cancel();
    _hudTimer?.cancel();
    _pagesMoved.dispose();
    super.dispose();
  }

  /// `A` hides the sheet while the header stays; showing the chrome again brings it back.
  var _sheetHidden = false;

  /// The "Back to where you were" chip (T719): shown when a jump adds to the trail, gone after
  /// [jumpBackChipLifetime], when the trail empties, or while the chrome is up (the sheet has a Back action then).
  var _chipShown = false;
  Timer? _chipTimer;

  void _trailChanged(int before, int now) {
    _chipTimer?.cancel();
    if (now > before) {
      setState(() => _chipShown = true);
      _chipTimer = Timer(jumpBackChipLifetime, () {
        if (mounted) setState(() => _chipShown = false);
      });
    } else if (_chipShown) {
      setState(() => _chipShown = false);
    }
  }

  /// Bookmark, contents, search and go-to.
  List<ReaderSheetAction> get _sheetActions => [
    if (_controller.canGoBack)
      (label: 'Back', key: const Key('sheet.back'), onTap: _controller.goBack),
    (
      label: _hereBookmark == null ? 'Bookmark' : 'Remove bookmark',
      key: const Key('sheet.bookmark'),
      onTap: () => unawaited(_toggleBookmark()),
    ),
    (
      label: 'Notes',
      key: const Key('sheet.annotations'),
      onTap: () => unawaited(_openAnnotations()),
    ),
    if (_navigation?.canAutoScroll ?? false)
      (
        label: ref.read(autoScrollProvider(widget.bookId)).running
            ? 'Stop auto-scroll'
            : 'Auto-scroll',
        key: const Key('sheet.autoScroll'),
        onTap: _toggleAutoScroll,
      ),
    (label: 'Contents', key: const Key('sheet.contents'), onTap: _openToc),
    (label: 'Search', key: const Key('sheet.search'), onTap: _openSearch),
    (label: 'Go to', key: const Key('sheet.goto'), onTap: _openGoTo),
  ];

  Future<void> _openSearch() async {
    final state = widget.state;
    final hit = await showReaderSheet<SearchHit>(
      context,
      state.prefs.theme,
      SearchSheet(
        doc: state.doc,
        theme: state.prefs.theme,
        search: _controller.search,
      ),
    );
    if (hit == null || !mounted) return;
    _controller
      ..goToHit(hit)
      ..hideChrome();
  }

  Future<void> _openGoTo() async {
    final state = widget.state;
    final layout = state.layout;
    if (layout == null) return;
    final percent = await _controller.percentOf(
      ref.read(readerControllerProvider(widget.bookId)).value!.position,
    );
    if (!mounted) return;
    final target = await showReaderSheet<GoToTarget>(
      context,
      state.prefs.theme,
      GoToSheet(
        theme: state.prefs.theme,
        percent: percent,
        pageCount: layout.pageCount,
        showPages: !layout.reflowable,
      ),
    );
    if (target == null || !mounted) return;
    final page = target.page, pct = target.percent;
    if (page != null) await _controller.goToPage(page);
    if (pct != null) await _controller.goToPercent(pct);
    _controller.hideChrome();
  }

  /// The book's highlights, notes and bookmarks; a pick goes there.
  Future<void> _openAnnotations() async {
    final outline = await _controller.outline();
    if (!mounted) return;
    final state = widget.state;
    final picked = await showReaderSheet<Annotation>(
      context,
      state.prefs.theme,
      Consumer(
        builder: (context, ref, _) => AnnotationsSheet(
          theme: state.prefs.theme,
          annotations:
              ref.watch(bookAnnotationsProvider(widget.bookId)).value ??
              const [],
          orphaned: ref.watch(orphanedAnnotationsProvider(widget.bookId)),
          outline: outline,
          fixedLayout: !state.info.reflowable,
          onSelected: (a) => Navigator.of(context).pop(a),
          onDelete: (a) => deleteAnnotationWithUndo(
            context,
            ref,
            a,
            ref.read(appDatabaseProvider).requireValue.annotations,
            snack: false,
          ),
          onDeleteAll: () => unawaited(
            deleteAllAnnotations(
              context,
              ref.read(appDatabaseProvider).requireValue.annotations,
              widget.bookId,
            ),
          ),
          undoBanner: UndoBanner(
            text: state.prefs.theme.text,
            dim: state.prefs.theme.dim,
          ),
          footer: ExportFooter(bookId: widget.bookId, theme: state.prefs.theme),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    _controller
      ..goTo(picked.range.start)
      ..hideChrome();
  }

  Future<void> _openToc() async {
    final items = await _controller.outline();
    if (!mounted) return;
    final state = widget.state;
    final picked = await showReaderSheet<OutlineItem>(
      context,
      state.prefs.theme,
      TocSheet(
        items: items,
        position: ref
            .read(readerControllerProvider(widget.bookId))
            .value!
            .position,
        theme: state.prefs.theme,
        onSelected: (item) => Navigator.of(context).pop(item),
      ),
    );
    if (picked == null || !mounted) return;
    _controller
      ..goTo(picked.target)
      ..hideChrome();
  }

  @override
  void didUpdateWidget(ReaderBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.chromeVisible && !oldWidget.state.chromeVisible) {
      _sheetHidden = false;
      unawaited(_refreshBookmark());
    }
    if (oldWidget.state.trailDepth != widget.state.trailDepth) {
      _trailChanged(oldWidget.state.trailDepth, widget.state.trailDepth);
    }
  }

  /// The bookmark on the page at the top of the screen, if any (the sheet's Bookmark / Remove bookmark).
  Annotation? _hereBookmark;

  Future<Annotation?> _bookmarkOnScreen() async {
    final db = ref.read(appDatabaseProvider).value;
    final s = ref.read(readerControllerProvider(widget.bookId)).value;
    final layout = s?.layout;
    if (db == null || s == null || layout == null) return null;
    final here = await layout.geometry.locate(s.position);
    final marks = await db.annotations
        .watchChapter(widget.bookId, s.position.chapter)
        .first;
    for (final b in marks) {
      if (b.kind != AnnotationKind.bookmark) continue;
      if (ref.read(pendingDeletesProvider).contains(b.id)) continue;
      if ((await layout.geometry.locate(b.range.start)).page == here.page) {
        return b;
      }
    }
    return null;
  }

  Future<void> _refreshBookmark() async {
    final Annotation? b;
    try {
      b = await _bookmarkOnScreen();
    } on Object {
      return; // laid out again meanwhile: the label stays until the chrome shows next
    }
    if (mounted && b?.id != _hereBookmark?.id) {
      setState(() => _hereBookmark = b);
    }
  }

  /// Adds a bookmark at the top of the screen, or removes the one on that page.
  Future<void> _toggleBookmark() async {
    final actions = _annotationActions;
    if (actions == null) return;
    final existing = await _bookmarkOnScreen();
    if (existing != null) {
      if (!mounted) return;
      deleteAnnotationWithUndo(context, ref, existing, actions.repo);
    } else {
      final pos = ref.read(readerControllerProvider(widget.bookId)).value;
      if (pos == null) return;
      await actions.bookmark(pos.position);
    }
    await _refreshBookmark();
  }

  ReaderController get _controller =>
      ref.read(readerControllerProvider(widget.bookId).notifier);

  ReaderNavigation? get _navigation => _view.currentState as ReaderNavigation?;

  /// A non-primary mouse button on the page (T717): right click = next page, Shift+right click or Back = previous
  /// page, Forward = next page.
  void _mouseButton(int buttons) {
    final action = readerMouseButtonAction(
      buttons: buttons,
      shiftHeld: HardwareKeyboard.instance.isShiftPressed,
    );
    if (action == null) return;
    _navigation?.page(forward: action == ReaderTapAction.nextPage);
  }

  /// The mouse's Back and Forward buttons have no tap callback, so they are read from the raw press.
  void _mouseSideButton(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.mouse) return;
    if (e.buttons == kBackMouseButton && _controller.canGoBack) {
      _controller.goBack();
    } else if (e.buttons == kBackMouseButton ||
        e.buttons == kForwardMouseButton) {
      _mouseButton(e.buttons);
    }
  }

  /// Desktop: the header is shown while the mouse is over the top band (T720), so × is reachable without a click.
  var _hoverHeader = false;

  void _hoverHeaderCheck(PointerHoverEvent e) {
    if (e.kind != PointerDeviceKind.mouse) return;
    final over =
        e.position.dy < readerHeaderHeight + MediaQuery.paddingOf(context).top;
    if (over != _hoverHeader) setState(() => _hoverHeader = over);
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  AutoScrollController get _autoScroll =>
      ref.read(autoScrollProvider(widget.bookId).notifier);

  /// Starts or stops auto-scroll (the sheet's action, Ctrl+Space). Starting closes the chrome: it would hold it.
  void _toggleAutoScroll() {
    if (ref.read(autoScrollProvider(widget.bookId)).running) {
      _autoScroll.stop();
      return;
    }
    if (!(_navigation?.canAutoScroll ?? false)) return;
    _controller.hideChrome();
    _clearSelection();
    _autoScroll.start();
    _showHud();
  }

  /// The HUD fades after [autoScrollHudLifetime]; a pointer move or a tap brings it back.
  var _hudShown = false;
  Timer? _hudTimer;

  void _showHud() {
    _hudTimer?.cancel();
    _hudTimer = Timer(autoScrollHudLifetime, () {
      if (mounted) setState(() => _hudShown = false);
    });
    if (!_hudShown) setState(() => _hudShown = true);
  }

  var _autoHeld = false;

  /// Any pointer or key event in the reader is input for the session timer.
  void _recordInput() {
    if (!ref.read(sessionRecordingEnabledProvider)) return;
    ref.read(sessionRecorderProvider(widget.bookId)).value?.input();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    _recordInput();
    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    if (ctrl && key == LogicalKeyboardKey.space && event is KeyDownEvent) {
      _toggleAutoScroll();
      return KeyEventResult.handled;
    }
    if (ref.read(autoScrollProvider(widget.bookId)).running && !ctrl) {
      // While it runs: Up/Down change the speed, Esc stops (the usual meanings of these keys are suspended).
      if (key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown) {
        key == LogicalKeyboardKey.arrowUp
            ? _autoScroll.faster()
            : _autoScroll.slower();
        _showHud();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.escape) {
        _autoScroll.stop();
        return KeyEventResult.handled;
      }
    }
    _autoScroll.nudge();
    final selection = _selection;
    if (ctrl && key == LogicalKeyboardKey.keyC && selection != null) {
      unawaited(_copy(selection));
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyF) {
      unawaited(_openSearch());
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyD) {
      unawaited(_toggleBookmark());
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyG) {
      unawaited(_openGoTo());
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyT) {
      unawaited(_openToc());
      return KeyEventResult.handled;
    }
    if (HardwareKeyboard.instance.isAltPressed &&
        key == LogicalKeyboardKey.arrowLeft &&
        _controller.canGoBack) {
      _controller.goBack();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      if (_selection != null) {
        _clearSelection();
      } else if (widget.state.chromeVisible) {
        _controller.hideChrome();
      } else {
        _close();
      }
      return KeyEventResult.handled;
    }
    if (!ctrl &&
        (key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end)) {
      unawaited(
        _controller.goToPercent(key == LogicalKeyboardKey.home ? 0 : 1),
      );
      return KeyEventResult.handled;
    }
    if (!ctrl && _sizeKey(key)) return KeyEventResult.handled;
    final nav = _navigation;
    if (nav == null) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.pageDown || key == LogicalKeyboardKey.space) {
      nav.page(forward: true);
    } else if (key == LogicalKeyboardKey.pageUp) {
      nav.page(forward: false);
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowRight) {
      nav.step(forward: true);
    } else if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowLeft) {
      nav.step(forward: false);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// `+` / `-` step the text size along the sheet's size steps (reflowable books only). True when [key] was one.
  bool _sizeKey(LogicalKeyboardKey key) {
    final bigger =
        key == LogicalKeyboardKey.add ||
        key == LogicalKeyboardKey.numpadAdd ||
        key == LogicalKeyboardKey.equal;
    final smaller =
        key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract;
    if (!bigger && !smaller) return false;
    final state = widget.state;
    if (!state.info.reflowable) return true;
    final steps = readerSizeSteps;
    final now = state.prefs.sizePt;
    var i = 0;
    for (var k = 0; k < steps.length; k++) {
      if ((steps[k] - now).abs() < (steps[i] - now).abs()) i = k;
    }
    final to = (i + (bigger ? 1 : -1)).clamp(0, steps.length - 1);
    if (steps[to] != now) {
      unawaited(_controller.setPrefs(state.prefs.copyWith(sizePt: steps[to])));
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    // Measures the book's chapter lengths in the background (stats: time remaining); stops when the reader closes.
    if (ref.watch(chapterScanEnabledProvider)) {
      ref.watch(scanChapterLengthsProvider(widget.bookId));
    }
    // Records the reading session. Reporting the position is idempotent, so doing it per build is cheap.
    final recorder = ref.watch(sessionRecordingEnabledProvider)
        ? ref.watch(sessionRecorderProvider(widget.bookId)).value
        : null;
    recorder?.position(state.position);
    // Keeps auto-scroll alive with the reader; the view runs it (T734). It holds while the chrome, a sheet or a
    // selection is open.
    ref.watch(autoScrollProvider(widget.bookId).select((s) => s.running));
    final autoHeld = state.chromeVisible || _selection != null;
    if (autoHeld != _autoHeld) {
      _autoHeld = autoHeld;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _autoScroll.setHeld(autoHeld);
      });
    }
    final theme = state.prefs.theme;
    final fade = motionDuration(context, BkMotion.fast);
    final sheetVisible = state.chromeVisible && !_sheetHidden;
    final chipVisible = _chipShown && state.trailDepth > 0 && !sheetVisible;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        _recordInput();
        _autoScroll.pointerDown();
        if (_hudShown || ref.read(autoScrollProvider(widget.bookId)).running) {
          _showHud();
        }
      },
      onPointerUp: (_) => _autoScroll.pointerUp(),
      onPointerCancel: (_) => _autoScroll.pointerUp(),
      onPointerMove: (_) => _recordInput(),
      onPointerHover: (e) {
        _recordInput();
        _hoverHeaderCheck(e);
        if (ref.read(autoScrollProvider(widget.bookId)).running) _showHud();
      },
      onPointerSignal: (_) {
        _recordInput();
        _autoScroll.nudge();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = constraints.biggest;
                    if (state.layout?.viewport != size) {
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _controller.setViewport(size),
                      );
                    }
                    return Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerDown: _mouseSideButton,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onSecondaryTapUp: (d) {
                          if (d.kind == PointerDeviceKind.mouse) {
                            _mouseButton(kSecondaryButton);
                          }
                        },
                        onTapUp: (d) {
                          final sel = _selection;
                          final tapped = sel == null
                              ? _pages.annotationAtGlobal(d.globalPosition)
                              : null;
                          final word = sel == null && tapped == null
                              ? _pages.underlineAtGlobal(
                                  d.globalPosition,
                                  widget.bookId,
                                )
                              : null;
                          switch (readerTapAction(
                            kind: d.kind,
                            x: d.localPosition.dx,
                            width: size.width,
                            hasSelection: sel != null,
                            shiftHeld: HardwareKeyboard.instance.isShiftPressed,
                            onAnnotation: tapped != null,
                            onVocabWord: word != null,
                          )) {
                            case ReaderTapAction.extendSelection:
                              _extendSelection(sel!, d.globalPosition);
                            case ReaderTapAction.clearSelection:
                              _clearSelection();
                            case ReaderTapAction.openAnnotation:
                              ref
                                  .read(
                                    readerSelectionProvider(widget.bookId)
                                        .notifier,
                                  )
                                  .set(
                                    ReaderSelection(
                                      start: tapped!.range.start,
                                      end: tapped.range.end,
                                      annotationId: tapped.id,
                                    ),
                                  );
                            case ReaderTapAction.lookupWord:
                              unawaited(
                                _lookup(
                                  ReaderSelection(
                                    start: word!.start,
                                    end: word.end,
                                  ),
                                ),
                              );
                            case ReaderTapAction.toggleChrome:
                              _controller.toggleChrome();
                            case ReaderTapAction.none:
                              break;
                            case ReaderTapAction.previousPage:
                              _navigation?.page(forward: false);
                            case ReaderTapAction.nextPage:
                              _navigation?.page(forward: true);
                          }
                        },
                        child: state.layout == null
                            ? const SizedBox.expand()
                            : NotificationListener<ScrollNotification>(
                                onNotification: (_) {
                                  _pagesMoved.tick();
                                  return false;
                                },
                                child: SelectionGestures(
                                  bookId: widget.bookId,
                                  pages: _pages,
                                  onLookup: (sel) => unawaited(_lookup(sel)),
                                  child: state.prefs.mode == ReadingMode.paged
                                      ? PagedReaderView(
                                          key: _view,
                                          bookId: widget.bookId,
                                          state: state,
                                          pages: _pages,
                                        )
                                      : ScrollReaderView(
                                          key: _view,
                                          bookId: widget.bookId,
                                          state: state,
                                          pages: _pages,
                                        ),
                                ),
                              ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                child: SelectionHandles(
                  bookId: widget.bookId,
                  pages: _pages,
                  theme: theme,
                  repaint: _pagesMoved,
                ),
              ),
            ),
            Positioned.fill(
              child: SafeArea(
                child: SelectionToolbar(
                  bookId: widget.bookId,
                  pages: _pages,
                  theme: theme,
                  repaint: _pagesMoved,
                  actions: _toolbarActions,
                  hidden: _lookupOpen,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + 24,
              child: Consumer(
                builder: (context, ref, _) {
                  final auto = ref.watch(autoScrollProvider(widget.bookId));
                  final visible = auto.running && _hudShown && !sheetVisible;
                  return IgnorePointer(
                    ignoring: !visible,
                    child: AnimatedOpacity(
                      key: const Key('reader.autoScrollHud'),
                      opacity: visible ? 1 : 0,
                      duration: fade,
                      child: Center(
                        child: AutoScrollHud(
                          theme: theme,
                          step: auto.step,
                          onSlower: _autoScroll.slower,
                          onFaster: _autoScroll.faster,
                          onStop: _autoScroll.stop,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom:
                  MediaQuery.paddingOf(context).bottom +
                  24 +
                  (_hudShown ? 60 : 0),
              child: IgnorePointer(
                ignoring: !chipVisible,
                child: AnimatedOpacity(
                  key: const Key('reader.jumpBack'),
                  opacity: chipVisible ? 1 : 0,
                  duration: fade,
                  child: Center(
                    child: JumpBackChip(
                      theme: theme,
                      onTap: _controller.goBack,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: IgnorePointer(
                ignoring: !state.chromeVisible && !_hoverHeader,
                child: AnimatedOpacity(
                  key: const Key('reader.chrome'),
                  opacity: state.chromeVisible || _hoverHeader ? 1 : 0,
                  duration: fade,
                  child: ReaderHeader(
                    title: state.book.title ?? state.info.title ?? 'Untitled',
                    caption: ref.watch(readerCaptionEnabledProvider)
                        ? readerProgressCaption(
                            ref
                                .watch(bookProgressProvider(widget.bookId))
                                .value
                                ?.percent,
                            ref
                                .watch(bookRemainingProvider(widget.bookId))
                                ?.time,
                          )
                        : null,
                    theme: theme,
                    onSettings: () =>
                        setState(() => _sheetHidden = !_sheetHidden),
                    onClose: _close,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                ignoring: !sheetVisible,
                child: AnimatedOpacity(
                  key: const Key('reader.sheet'),
                  opacity: sheetVisible ? 1 : 0,
                  duration: fade,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: ReaderSheet(
                        prefs: state.prefs,
                        reflowable: state.info.reflowable,
                        bottomInset: MediaQuery.paddingOf(context).bottom,
                        onChanged: (p) => unawaited(_controller.setPrefs(p)),
                        actions: _sheetActions,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
