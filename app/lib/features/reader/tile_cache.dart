import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Identifies one rendered tile: which layout (signature, or the document for fixed layout), page, scale,
/// tile row and how it was painted.
typedef TileKey = ({
  String layout,
  int page,
  double scale,
  int y,
  int h,
  bool invertText,
  int background,
});

/// Decoded tiles, LRU, capped in bytes (DESIGN §7.2).
abstract interface class TileCache {
  /// A clone of the cached image (the caller disposes it), or null.
  ui.Image? get(TileKey key);

  /// Takes ownership of [image]; may evict (and dispose) least recently used tiles.
  void put(TileKey key, ui.Image image);

  /// Bytes held (4 per pixel).
  int get bytes;
  int get capBytes;
  void clear();
}

/// [TileCache] over an insertion-ordered map. Images handed out are clones, so evicting a tile never
/// disposes an image a widget is still painting.
final class LruTileCache implements TileCache {
  LruTileCache({required this.capBytes});

  @override
  final int capBytes;
  final _tiles = <TileKey, ui.Image>{};
  var _bytes = 0;

  @override
  int get bytes => _bytes;

  static int _size(ui.Image i) => i.width * i.height * 4;

  @override
  ui.Image? get(TileKey key) {
    final image = _tiles.remove(key);
    if (image == null) return null;
    _tiles[key] = image; // most recently used
    return image.clone();
  }

  @override
  void put(TileKey key, ui.Image image) {
    final old = _tiles.remove(key);
    if (old != null) {
      _bytes -= _size(old);
      old.dispose();
    }
    if (_size(image) > capBytes) {
      image.dispose();
      return;
    }
    _tiles[key] = image;
    _bytes += _size(image);
    while (_bytes > capBytes) {
      final oldest = _tiles.keys.first;
      final evicted = _tiles.remove(oldest)!;
      _bytes -= _size(evicted);
      evicted.dispose();
    }
  }

  @override
  void clear() {
    for (final image in _tiles.values) {
      image.dispose();
    }
    _tiles.clear();
    _bytes = 0;
  }
}

/// The cap of DESIGN §7.2: 100 MB on Android, 150 MB on desktop.
int tileCacheCapBytes(TargetPlatform platform) =>
    (platform == TargetPlatform.android ? 100 : 150) * 1024 * 1024;

/// The app's tile cache. On Android it is emptied when the app is paused.
final tileCacheProvider = Provider<TileCache>((ref) {
  final cache = LruTileCache(
    capBytes: tileCacheCapBytes(defaultTargetPlatform),
  );
  final listener = defaultTargetPlatform == TargetPlatform.android
      ? AppLifecycleListener(onPause: cache.clear)
      : null;
  ref.onDispose(() {
    listener?.dispose();
    cache.clear();
  });
  return cache;
});
