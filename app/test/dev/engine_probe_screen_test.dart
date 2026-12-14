import 'dart:async';
import 'dart:ui' as ui;

import 'package:boooookkkss/dev/engine_probe.dart';
import 'package:boooookkkss/dev/engine_probe_screen.dart';
import 'package:boooookkkss/main.dart';
import 'package:boooookkkss/shell/router.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader_ffi/reader_ffi.dart';

import '../support/app_overrides.dart';

void main() {
  late _FakeEngine engine;
  late EngineProbeController controller;

  setUp(() => engine = _FakeEngine());

  // The controller is made inside the test body: futures it creates in setUp would belong to the
  // real zone, and their continuations would never run under the tester's fake async.
  Future<void> pumpScreen(WidgetTester tester, List<String> paths) {
    controller = EngineProbeController(
      startEngine: () async {
        engine.starts++;
        return engine;
      },
    );
    return tester.pumpWidget(
      MaterialApp(
        home: EngineProbeScreen(fixturePaths: paths, controller: controller),
      ),
    );
  }

  // The fake engine completes everything in microtasks: the first pump runs them (after its frame),
  // the second rebuilds with the result.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    expect(controller.state, isNot(isA<ProbeLoading>()));
    await tester.pump();
  }

  testWidgets('lists fixtures by file name and starts idle', (tester) async {
    await pumpScreen(tester, ['/f/a.epub', r'C:\f\b.pdf']);
    expect(find.text('a.epub'), findsOneWidget);
    expect(find.text('b.pdf'), findsOneWidget);
    expect(find.text('Pick a fixture'), findsOneWidget);
    expect(engine.starts, 0);
  });

  testWidgets('tapping a fixture shows page 1 as a grid of tiles', (
    tester,
  ) async {
    engine.pageSize = const ui.Size(400, 600);
    final opening = engine.openGate = Completer<void>();
    await pumpScreen(tester, ['/f/a.epub']);
    await tester.tap(find.text('a.epub'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    opening.complete();
    await settle(tester);
    if (controller.state case ProbeFailed(:final message)) fail(message);
    expect(find.text('page 1 of 7'), findsOneWidget);
    final doc = engine.docs.single;
    expect(doc.laidOutWith, probeLayout);
    // 400×600 px in 256 px tiles: 2 columns × 3 rows, edge tiles cropped.
    expect(
      doc.tiles.map((r) => (r.page, r.x, r.y, r.w, r.h)),
      unorderedEquals([
        (0, 0, 0, 256, 256),
        (0, 256, 0, 144, 256),
        (0, 0, 256, 256, 256),
        (0, 256, 256, 144, 256),
        (0, 0, 512, 256, 88),
        (0, 256, 512, 144, 88),
      ]),
    );
    expect(
      find.descendant(
        of: find.byKey(EngineProbeScreen.pageKey),
        matching: find.byType(RawImage),
      ),
      findsNWidgets(6),
    );
  });

  testWidgets('picking another fixture closes the first document', (
    tester,
  ) async {
    await pumpScreen(tester, ['/f/a.epub', '/f/b.pdf']);
    await tester.tap(find.text('a.epub'));
    await settle(tester);
    await tester.tap(find.text('b.pdf'));
    await settle(tester);

    expect(controller.state, isA<ProbeShown>());
    expect((controller.state as ProbeShown).path, '/f/b.pdf');
    expect(engine.docs.map((d) => d.path), ['/f/a.epub', '/f/b.pdf']);
    expect(engine.docs.first.closed, isTrue);
    expect(engine.docs.last.closed, isFalse);
    expect(engine.starts, 1);
  });

  testWidgets('a quick second pick wins; the first book is closed unseen', (
    tester,
  ) async {
    final opening = engine.openGate = Completer<void>();
    await pumpScreen(tester, ['/f/a.epub', '/f/b.pdf']);
    await tester.tap(find.text('a.epub'));
    await tester.pump();
    await tester.tap(find.text('b.pdf')); // while a.epub is still opening
    await tester.pump();
    opening.complete();
    await settle(tester);

    expect((controller.state as ProbeShown).path, '/f/b.pdf');
    expect(engine.docs.map((d) => d.path), ['/f/a.epub', '/f/b.pdf']);
    expect(engine.docs.first.tiles, isEmpty, reason: 'stale book not rendered');
    expect(engine.docs.first.closed, isTrue);
    expect(engine.docs.last.closed, isFalse);
  });

  testWidgets('an open failure is shown, not thrown', (tester) async {
    engine.failOpen = true;
    await pumpScreen(tester, ['/f/bad.epub']);
    await tester.tap(find.text('bad.epub'));
    await settle(tester);
    expect(find.byKey(EngineProbeScreen.errorKey), findsOneWidget);
    expect(find.textContaining('cannot open'), findsOneWidget);
  });

  testWidgets('a failed tile cancels the others and shows the error', (
    tester,
  ) async {
    engine
      ..failTile = 2
      ..holdTiles = true; // the other tiles stay in flight until cancelled
    await pumpScreen(tester, ['/f/a.epub']);
    await tester.tap(find.text('a.epub'));
    await settle(tester);
    expect(find.byKey(EngineProbeScreen.errorKey), findsOneWidget);
    expect(find.textContaining('render failed'), findsOneWidget);
    // 300×300 px is a 2×2 grid; tile 2 failed, the rest were cancelled.
    expect(engine.docs.single.cancelled, containsAll([0, 1, 3]));
  });

  testWidgets('shutdown closes the document and disposes the engine', (
    tester,
  ) async {
    await pumpScreen(tester, ['/f/a.epub']);
    await tester.tap(find.text('a.epub'));
    await settle(tester);
    await tester.pumpWidget(const SizedBox());
    await controller.shutdown();
    expect(engine.docs.single.closed, isTrue);
    expect(engine.disposed, isTrue);
  });

  testWidgets('the probe route is registered outside release builds', (
    tester,
  ) async {
    final paths = createRouter().configuration.routes.whereType<GoRoute>().map(
      (r) => r.path,
    );
    expect(paths, contains(engineProbeRoute));
  });

  testWidgets('outside release builds the home screen links to the probe', (
    tester,
  ) async {
    await tester.pumpWidget(BoooookkkssApp(overrides: appTestOverrides()));
    await tester.tap(find.byKey(HomeScreen.engineProbeButtonKey));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EngineProbeScreen), findsOneWidget);
  });
}

final class _FakeEngine implements ReaderEngine {
  var starts = 0;
  var disposed = false;
  var failOpen = false;
  int? failTile;
  var holdTiles = false;
  Completer<void>? openGate;
  ui.Size pageSize = const ui.Size(300, 300);
  final docs = <_FakeDoc>[];

  @override
  Future<BookDocument> open(String path) async {
    await openGate?.future;
    if (failOpen) throw StateError('cannot open $path');
    final doc = _FakeDoc(path, pageSize, failTile, holdTiles: holdTiles);
    docs.add(doc);
    return doc;
  }

  @override
  Future<void> registerFont({
    required String family,
    required String path,
    bool bold = false,
    bool italic = false,
  }) async {}

  @override
  Future<void> dispose() async => disposed = true;
}

final class _FakeDoc implements BookDocument {
  _FakeDoc(this.path, this.size, this.failTile, {required this.holdTiles});

  final String path;
  final ui.Size size;
  final int? failTile;

  /// Tiles other than [failTile] never finish on their own; cancelling fails them, as libreader does.
  final bool holdTiles;
  LayoutParams? laidOutWith;
  final tiles = <TileRequest>[];
  final cancelled = <int>{};
  var closed = false;

  @override
  DocInfo get info => const DocInfo(
    format: BookFormat.epub,
    reflowable: true,
    chapterCount: 1,
    pageCount: 7,
    hasTextLayer: true,
  );

  @override
  Future<int> layout(LayoutParams p) async {
    laidOutWith = p;
    return 7;
  }

  @override
  Future<ui.Size> pageSize(int page) async => size;

  @override
  TileRequestHandle renderTile(TileRequest r) {
    final index = tiles.length;
    tiles.add(r);
    if (index == failTile) {
      return _FakeTile(Future.error(StateError('render failed')), () {});
    }
    if (!holdTiles) {
      return _FakeTile(_image(r.w, r.h), () => cancelled.add(index));
    }
    final held = Completer<ui.Image>();
    return _FakeTile(held.future, () {
      cancelled.add(index);
      if (!held.isCompleted) held.completeError(StateError('cancelled'));
    });
  }

  @override
  Future<Location> pageToLocation(int page) => throw UnimplementedError();

  @override
  Future<int> locationToPage(Location loc) => throw UnimplementedError();

  @override
  Future<CoverImage?> cover({int maxW = 600, int maxH = 900}) =>
      throw UnimplementedError();

  @override
  Future<PageText> pageText(int page) => throw UnimplementedError();

  @override
  Future<String> chapterTextRange(int chapter, int start, int end) =>
      throw UnimplementedError();

  @override
  Future<int> chapterLength(int chapter) => throw UnimplementedError();

  @override
  Future<List<SearchHit>> search(String query, {int maxHits = 500}) =>
      throw UnimplementedError();

  @override
  Future<List<OutlineItem>> outline({required String bookId}) =>
      throw UnimplementedError();

  @override
  Future<void> close() async => closed = true;
}

final class _FakeTile implements TileRequestHandle {
  _FakeTile(this.image, this._onCancel);

  @override
  final Future<ui.Image> image;
  final void Function() _onCancel;

  @override
  void cancel() => _onCancel();
}

// Synchronous, so it completes under the widget tester's fake async zone.
Future<ui.Image> _image(int w, int h) {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(w, h);
  picture.dispose();
  return Future.value(image);
}
