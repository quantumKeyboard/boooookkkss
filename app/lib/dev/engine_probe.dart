/// Dev-only (T106 tracer bullet): opens a book through reader_ffi and renders page 1 as tiles.
/// Temporary — the real reader (Phase 3) replaces it.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:ui' as ui;

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:reader_ffi/reader_ffi.dart';

/// Reflowable books are laid out at this page box and font size.
const probeLayout = LayoutParams(
  pageWidthPt: 400,
  pageHeightPt: 600,
  fontSizePt: 16,
);

/// Edge of a square tile, device pixels.
const probeTileSize = 256;

/// Device pixels per point.
const probeScale = 1.0;

/// The reader theme whose background the probe's pages are drawn on.
const probeTheme = ReaderThemes.paper;

/// Paper behind the page, for libreader's `background_rgba` (`0xRRGGBBAA`), from the reader theme.
final probePaperRgba = probeTheme.engineBackgroundRgba;

/// Book files the probe lists.
const probeExtensions = {'.epub', '.pdf', '.mobi', '.fb2', '.cbz'};

/// Page 1 of a document, rendered: tiles in row-major order. Owns the tile images.
final class ProbedPage {
  ProbedPage({
    required this.info,
    required this.pageCount,
    required this.pageSizePt,
    required this.scale,
    required List<ProbeTile> tiles,
  }) : tiles = List.unmodifiable(tiles);

  final DocInfo info;
  final int pageCount;
  final ui.Size pageSizePt;
  final double scale;
  final List<ProbeTile> tiles;

  /// The page in device pixels.
  ui.Size get sizePx => ui.Size(
    (pageSizePt.width * scale).ceilToDouble(),
    (pageSizePt.height * scale).ceilToDouble(),
  );

  void dispose() {
    for (final t in tiles) {
      t.image.dispose();
    }
  }
}

/// One rendered tile and where it sits on the page, device pixels.
final class ProbeTile {
  const ProbeTile({required this.x, required this.y, required this.image});

  final int x;
  final int y;
  final ui.Image image;
}

/// Lays [doc] out with [probeLayout] and renders page 1 (index 0) as a grid of tiles that covers it
/// exactly (edge tiles are cropped to the page). If any tile fails, the others are cancelled or
/// disposed and the error is rethrown.
Future<ProbedPage> renderFirstPage(BookDocument doc) async {
  final pageCount = await doc.layout(probeLayout);
  final sizePt = await doc.pageSize(0);
  final widthPx = (sizePt.width * probeScale).ceil();
  final heightPx = (sizePt.height * probeScale).ceil();

  final requests = <(int, int, TileRequestHandle)>[];
  for (var y = 0; y < heightPx; y += probeTileSize) {
    for (var x = 0; x < widthPx; x += probeTileSize) {
      final handle = doc.renderTile(
        TileRequest(
          page: 0,
          scale: probeScale,
          x: x,
          y: y,
          w: _min(probeTileSize, widthPx - x),
          h: _min(probeTileSize, heightPx - y),
          invertText: false,
          backgroundRgba: probePaperRgba,
        ),
      );
      requests.add((x, y, handle));
    }
  }

  Object? error;
  StackTrace? stack;
  final images = await Future.wait(
    requests.map(
      (r) => r.$3.image.then<ui.Image?>(
        (image) => image,
        onError: (Object e, StackTrace s) {
          if (error == null) {
            error = e;
            stack = s;
            for (final other in requests) {
              other.$3.cancel();
            }
          }
          return null;
        },
      ),
    ),
  );
  if (error != null) {
    for (final image in images) {
      image?.dispose();
    }
    Error.throwWithStackTrace(error!, stack!);
  }
  return ProbedPage(
    info: doc.info,
    pageCount: pageCount,
    pageSizePt: sizePt,
    scale: probeScale,
    tiles: [
      for (var i = 0; i < requests.length; i++)
        ProbeTile(x: requests[i].$1, y: requests[i].$2, image: images[i]!),
    ],
  );
}

int _min(int a, int b) => a < b ? a : b;

/// Byte-exact copies of two repo fixtures, bundled as dev assets for devices that cannot see the
/// repo (Android). Removed with the probe when the Phase 3 reader lands.
const probeBundledFixtures = [
  'assets/dev_fixtures/alice-in-wonderland.epub',
  'assets/dev_fixtures/text-outline.pdf',
];

/// The book files the probe lists, sorted. The repository's `fixtures/` directory when it can be
/// found ([searchRepo]); otherwise [probeBundledFixtures] from [bundle], written to [extractTo]
/// (default: `probe_fixtures/` in the system temp directory, which is app-private on Android).
/// Books are opened from a stable file path, never from an asset or a content URI: libreader
/// reopens reflowable books by path (T108). File IO runs off the UI isolate.
Future<List<String>> locateProbeFixtures({
  AssetBundle? bundle,
  bool searchRepo = true,
  String? extractTo,
}) async {
  if (searchRepo) {
    final found = await _findRepoFixtures();
    if (found.isNotEmpty) return found;
  }
  final source = bundle ?? rootBundle;
  final files = <(String, TransferableTypedData)>[
    for (final asset in probeBundledFixtures)
      (
        asset.split('/').last,
        TransferableTypedData.fromList([
          Uint8List.sublistView(await source.load(asset)),
        ]),
      ),
  ];
  return Isolate.run(() {
    final dir = Directory(
      extractTo ?? '${Directory.systemTemp.path}/probe_fixtures',
    )..createSync(recursive: true);
    final paths = <String>[];
    for (final (name, data) in files) {
      final file = File('${dir.path}/$name');
      final bytes = data.materialize().asUint8List();
      // libreader may still hold an earlier copy open and reopen it by path: rewrite only if it differs.
      if (!file.existsSync() || file.lengthSync() != bytes.length) {
        file.writeAsBytesSync(bytes, flush: true);
      }
      paths.add(file.path);
    }
    return paths..sort();
  });
}

/// The book files in the repository's `fixtures/` directory, sorted; empty when it cannot be found.
/// Searches upwards from the working directory and from the executable. Runs off the UI isolate.
Future<List<String>> _findRepoFixtures() => Isolate.run(() {
  final starts = [Directory.current, File(Platform.resolvedExecutable).parent];
  for (final start in starts) {
    for (Directory? dir = start.absolute; dir != null;) {
      final fixtures = Directory('${dir.path}/fixtures');
      if (File('${fixtures.path}/expected.json').existsSync()) {
        final paths =
            fixtures
                .listSync()
                .whereType<File>()
                .map((f) => f.path)
                .where((p) => probeExtensions.any(p.toLowerCase().endsWith))
                .toList()
              ..sort();
        return paths;
      }
      final parent = dir.parent;
      dir = parent.path == dir.path ? null : parent;
    }
  }
  return <String>[];
});

/// What the probe screen shows.
sealed class ProbeState {
  const ProbeState();
}

final class ProbeIdle extends ProbeState {
  const ProbeIdle();
}

final class ProbeLoading extends ProbeState {
  const ProbeLoading(this.path);
  final String path;
}

final class ProbeShown extends ProbeState {
  const ProbeShown(this.path, this.page);
  final String path;
  final ProbedPage page;
}

final class ProbeFailed extends ProbeState {
  const ProbeFailed(this.path, this.message);
  final String path;
  final String message;
}

/// Opens one book at a time and renders its page 1. Starts the engine on first use; [shutdown]
/// closes the open book and disposes the engine. Whoever creates it calls [shutdown].
final class EngineProbeController extends ChangeNotifier {
  EngineProbeController({Future<ReaderEngine> Function()? startEngine})
    : _startEngine = startEngine ?? ReaderEngine.start;

  final Future<ReaderEngine> Function() _startEngine;
  ReaderEngine? _engine;
  BookDocument? _doc;
  // Serialises open/close so a quick second pick never races the first one's close.
  Future<void> _queue = Future.value();
  var _generation = 0;
  var _shutDown = false;
  Future<void>? _shutdownDone;

  ProbeState get state => _state;
  ProbeState _state = const ProbeIdle();

  void _set(ProbeState next) {
    final previous = _state;
    _state = next;
    if (previous is ProbeShown) previous.page.dispose();
    if (!_shutDown) notifyListeners();
  }

  /// Closes the current book and shows page 1 of the book at [path]. Errors become [ProbeFailed].
  Future<void> show(String path) {
    if (_shutDown) throw StateError('EngineProbeController was shut down');
    final generation = ++_generation;
    _set(ProbeLoading(path));
    return _queue = _queue.then((_) => _show(path, generation));
  }

  Future<void> _show(String path, int generation) async {
    bool stale() => _shutDown || generation != _generation;
    try {
      await _closeDoc();
      if (stale()) return;
      final engine = _engine ??= await _startEngine();
      if (stale()) return;
      final doc = _doc = await engine.open(path);
      if (stale()) return;
      final page = await renderFirstPage(doc);
      if (stale()) {
        page.dispose();
        return;
      }
      _set(ProbeShown(path, page));
    } catch (e) {
      if (!stale()) _set(ProbeFailed(path, '$e'));
    }
  }

  Future<void> _closeDoc() async {
    final doc = _doc;
    _doc = null;
    await doc?.close();
  }

  /// Releases the page, the book and the engine. Idempotent; the controller cannot be used after.
  Future<void> shutdown() => _shutdownDone ??= () async {
    _shutDown = true;
    _set(const ProbeIdle());
    await _queue;
    await _closeDoc();
    final engine = _engine;
    _engine = null;
    await engine?.dispose();
    dispose();
  }();
}
