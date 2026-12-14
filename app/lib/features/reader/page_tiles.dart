import 'dart:ui' as ui;

import 'package:domain/domain.dart' hide Rect;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'tile_cache.dart';

/// Tile height in device pixels (DESIGN §7.2: ≈512 px tall tiles).
const tileHeightPx = 512;

/// One page, cropped to `[cropTop, cropBottom]` points, drawn from full-width tiles about 512 device
/// pixels tall. Tiles come from the [TileCache] or are rendered; a render still running when the widget
/// goes away (scrolled out of the prefetch range) is cancelled.
class PageTiles extends ConsumerStatefulWidget {
  const PageTiles({
    super.key,
    required this.doc,
    required this.layoutKey,
    required this.page,
    required this.pageWidthPt,
    required this.cropTop,
    required this.cropBottom,
    required this.scale,
    required this.background,
    required this.backgroundRgba,
    this.invertText = false,
  });

  final BookDocument doc;

  /// Distinguishes layouts in the tile cache (the layout signature, or the document for fixed layout).
  final String layoutKey;
  final int page;
  final double pageWidthPt;
  final double cropTop;
  final double cropBottom;

  /// Logical pixels per point.
  final double scale;

  /// Drawn where a tile has not arrived yet.
  final Color background;

  /// The page background for libreader (`0xRRGGBBAA`).
  final int backgroundRgba;
  final bool invertText;

  /// The widget's size in logical pixels.
  Size get size => Size(
    pageWidthPt * scale,
    (cropBottom - cropTop).clamp(0, double.infinity) * scale,
  );

  @override
  ConsumerState<PageTiles> createState() => _PageTilesState();
}

final class _Tile {
  _Tile(this.key, this.yPx, this.hPx);

  final TileKey key;
  final int yPx; // from the crop top, device pixels
  final int hPx;
  ui.Image? image;
  TileRequestHandle? request;
}

class _PageTilesState extends ConsumerState<PageTiles> {
  List<_Tile> _tiles = const [];
  int _widthPx = 0;
  double _dpr = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _plan();
  }

  @override
  void didUpdateWidget(PageTiles old) {
    super.didUpdateWidget(old);
    if (old.doc != widget.doc ||
        old.layoutKey != widget.layoutKey ||
        old.page != widget.page ||
        old.cropTop != widget.cropTop ||
        old.cropBottom != widget.cropBottom ||
        old.scale != widget.scale ||
        old.invertText != widget.invertText ||
        old.backgroundRgba != widget.backgroundRgba) {
      _plan(force: true);
    }
  }

  void _plan({bool force = false}) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    if (!force && dpr == _dpr && _tiles.isNotEmpty) return;
    _dpr = dpr;
    _release();
    final w = widget;
    final s = w.scale * dpr;
    _widthPx = (w.pageWidthPt * s).ceil();
    final top = (w.cropTop * s).floor();
    final bottom = (w.cropBottom * s).ceil();
    final cache = ref.read(tileCacheProvider);
    final tiles = <_Tile>[];
    for (var y = top; y < bottom; y += tileHeightPx) {
      final h = (bottom - y) < tileHeightPx ? bottom - y : tileHeightPx;
      final key = (
        layout: w.layoutKey,
        page: w.page,
        scale: s,
        y: y,
        h: h,
        invertText: w.invertText,
        background: w.backgroundRgba,
      );
      final tile = _Tile(key, y - top, h)..image = cache.get(key);
      if (tile.image == null) _request(tile, s);
      tiles.add(tile);
    }
    _tiles = tiles;
  }

  void _request(_Tile tile, double s) {
    final handle = widget.doc.renderTile(
      TileRequest(
        page: widget.page,
        scale: s,
        x: 0,
        y: tile.key.y,
        w: _widthPx,
        h: tile.hPx,
        invertText: widget.invertText,
        backgroundRgba: widget.backgroundRgba,
      ),
    );
    tile.request = handle;
    handle.image.then(
      (image) {
        if (!mounted || tile.request != handle) {
          image.dispose();
          return;
        }
        tile.request = null;
        final cache = ref.read(tileCacheProvider);
        cache.put(tile.key, image.clone());
        setState(() => tile.image = image);
      },
      onError: (Object _) {
        // Cancelled (scrolled away, relaid out) or failed: the background stays.
        if (tile.request == handle) tile.request = null;
      },
    );
  }

  void _release() {
    for (final t in _tiles) {
      t.request?.cancel();
      t.request = null;
      t.image?.dispose();
      t.image = null;
    }
    _tiles = const [];
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: widget.size,
    painter: _TilesPainter(
      tiles: _tiles,
      dpr: _dpr,
      background: widget.background,
      ready: _tiles.where((t) => t.image != null).length,
    ),
  );
}

class _TilesPainter extends CustomPainter {
  _TilesPainter({
    required this.tiles,
    required this.dpr,
    required this.background,
    required this.ready,
  });

  final List<_Tile> tiles;
  final double dpr;
  final Color background;
  final int ready; // repaint when a tile arrives

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (final t in tiles) {
      final image = t.image;
      if (image == null) continue;
      final src = Rect.fromLTWH(
        0,
        0,
        image.width.toDouble(),
        image.height.toDouble(),
      );
      final dst = Rect.fromLTWH(
        0,
        t.yPx / dpr,
        image.width / dpr,
        image.height / dpr,
      );
      canvas.drawImageRect(image, src, dst, paint);
    }
  }

  @override
  bool shouldRepaint(_TilesPainter old) =>
      old.tiles != tiles || old.ready != ready || old.background != background;
}
