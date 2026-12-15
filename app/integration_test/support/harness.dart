// Helpers shared by the reader integration tests.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/features/reader/tile_cache.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
// ignore: implementation_imports
import 'package:reader_ffi/src/root_ffi.dart' show debugRootFfiBudget;

/// Prints a line the run's log keeps (timings, measurements).
void report(String line) {
  // ignore: avoid_print
  print(line);
}

/// The app with its data in [support] (not the user's) and the file picker answering [pick].
Future<void> pumpApp(
  WidgetTester tester,
  Directory support,
  String Function() pick,
) async {
  relaxRootFfiBudget();
  await tester.pumpWidget(
    BoooookkkssApp(
      overrides: [
        appSupportDirProvider.overrideWith((ref) async => support.path),
        pickBookFileProvider.overrideWithValue(() async => pick()),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> pumpUntil(
  WidgetTester tester,
  bool Function() done, {
  String what = 'condition',
  Duration timeout = const Duration(seconds: 60),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(deadline)) fail('timed out waiting for $what');
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> settle(WidgetTester tester, {int frames = 30}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The reader on screen: its container, book id and controller.
final class OpenReader {
  /// The reader on screen; with [bookId], the one of that book (another reader can still be leaving).
  OpenReader(WidgetTester tester, {String? bookId})
    : this._(
        tester,
        bookId == null
            ? find.byType(ReaderScreen)
            : find.byWidgetPredicate(
                (w) => w is ReaderScreen && w.bookId == bookId,
              ),
      );

  OpenReader._(WidgetTester tester, Finder finder)
    : container = ProviderScope.containerOf(tester.element(finder)),
      bookId = tester.widget<ReaderScreen>(finder).bookId;

  final ProviderContainer container;
  final String bookId;

  ReaderController get controller =>
      container.read(readerControllerProvider(bookId).notifier);
  ReaderState get state =>
      container.read(readerControllerProvider(bookId)).value!;
  TileCache get tiles => container.read(tileCacheProvider);
}

/// Taps [opener] and measures until the first page is laid out and shown (open-to-first-page) and until its first
/// tile is in the cache (first tile). Returns the reader.
Future<({OpenReader reader, int firstPageMs, int firstTileMs})> openAndTime(
  WidgetTester tester,
  Finder opener,
) async {
  final watch = Stopwatch()..start();
  await tester.tap(opener);
  await pumpUntil(
    tester,
    () => find.byType(PageTiles).evaluate().isNotEmpty,
    what: 'the first page',
  );
  final firstPage = watch.elapsedMilliseconds;
  final reader = OpenReader(tester);
  await pumpUntil(tester, () => reader.tiles.bytes > 0, what: 'the first tile');
  final firstTile = watch.elapsedMilliseconds;
  return (reader: reader, firstPageMs: firstPage, firstTileMs: firstTile);
}

/// The screen's pixels around [finder], logical coordinates relative to its top-left.
Future<List<int> Function(double x, double y)> pixelsOf(
  WidgetTester tester,
  Finder finder,
) async {
  RenderObject node = tester.renderObject(finder);
  while (node is! RenderRepaintBoundary) {
    node = node.parent!;
  }
  final boundary = node;
  final origin =
      tester.getTopLeft(finder) - boundary.localToGlobal(Offset.zero);
  final ratio = tester.view.devicePixelRatio;
  final image = await boundary.toImage(pixelRatio: ratio);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final w = image.width;
  return (double x, double y) {
    final px = ((origin.dx + x) * ratio).round(),
        py = ((origin.dy + y) * ratio).round();
    final i = (py * w + px) * 4;
    return [bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2)];
  };
}

/// The app runs in a debug build sharing the machine with the test runner, so a root FFI call that takes
/// microseconds is now and then descheduled past the 1 ms wall-clock budget: seen as 2 ms on the emulator
/// and 1.016 ms on Windows, both `lr_render_tile_async`, whose locks are held for microseconds, in
/// full-suite runs. reader_ffi's own suites relax it the same way (test/support/host_libreader.dart). Half a
/// frame still catches a call that really blocks (an open, a render).
void relaxRootFfiBudget() {
  debugRootFfiBudget = const Duration(milliseconds: 8);
}

/// Leaves the reader with its × (keys are covered by widget tests; profile runs can't send them) and lets
/// the position save finish: a test that ends in the reader closes the database under that save.
Future<void> closeReader(WidgetTester tester, OpenReader r) async {
  r.controller.toggleChrome();
  await settle(tester, frames: 6);
  await tester.tap(find.byKey(const Key('reader.close')));
  await settle(tester, frames: 10);
}
