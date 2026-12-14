import 'dart:async';
import 'dart:ffi';
import 'dart:isolate';
import 'dart:math' show Random;
import 'dart:ui' as ui;

import 'package:domain/domain.dart';
import 'package:ffi/ffi.dart';

import 'bindings.g.dart';
import 'errors.dart';
import 'native_ops.dart' show nativeString, readerErrorOf;
import 'native_library.dart' show openLibreader;
import 'root_ffi.dart';

/// One queued tile render.
abstract interface class TileRequestHandle {
  /// The tile, `TileRequest.w` × `TileRequest.h` device pixels. Fails with `ReaderException`: `range`
  /// for a page outside the current layout, `cancelled` after [cancel] (or when the document is closed
  /// or re-laid out first), `render` when MuPDF fails. The caller owns the image and must dispose it.
  /// A failure nobody listens to is dropped silently (not reported as an uncaught error): a dropped
  /// handle is a normal way to stop caring about a tile.
  Future<ui.Image> get image;

  /// Stops the render if it has not finished: [image] then fails with `ReaderError.cancelled`. A no-op
  /// once [image] has completed. Never blocks.
  void cancel();
}

/// Routes libreader's tile results (one [RawReceivePort] per engine) to their handles by request id, and
/// owns every pixel buffer it is posted: each is freed exactly once, whatever happened to its request.
final class TileRouter {
  TileRouter() : _request = calloc<lr_tile_request>() {
    // A RawReceivePort handler runs in the root zone. Bind it to this one so its errors, including the
    // debug budget report of a slow lr_free_pixels, reach the zone that started the engine.
    _port = RawReceivePort(
      Zone.current.bindUnaryCallbackGuarded<Object?>(_onResult),
      'reader_ffi tiles',
    );
  }

  // lr_cancel matches ids across the whole process-wide render pool, but this counter is per isolate (and
  // restarts on hot restart while the pool lives on). A random 31-bit prefix keeps isolates apart.
  static var _nextId = (Random().nextInt(1 << 31) << 32) + 1;

  late final RawReceivePort _port;
  // Reused: renderTile must not allocate on the calling isolate.
  final Pointer<lr_tile_request> _request;
  // Accepted by libreader, result not received yet.
  final _posting = <int, Tile>{};
  var _decoding = 0; // results received, pixels not yet freed
  Completer<void>? _idle;
  var _closed = false;

  /// Hands [tile] to libreader's render queue for the document at [doc]. A refused request fails [tile].
  void submit(Tile tile, int doc) {
    if (tile.isDone) return;
    if (_closed) {
      tile.fail(StateError('ReaderEngine was disposed'));
      return;
    }
    final r = tile.request;
    _request.ref
      ..page = r.page
      ..scale = r.scale
      ..x = r.x
      ..y = r.y
      ..w = r.w
      ..h = r.h
      ..invert_text = r.invertText ? 1 : 0
      ..background_rgba = r.backgroundRgba;
    final id = _nextId++;
    final port = _port.sendPort.nativePort;
    final refusal = rootFfiCall('lr_render_tile_async', (b) {
      final status = b.lr_render_tile_async(
        Pointer<lr_doc>.fromAddress(doc),
        _request,
        id,
        port,
      );
      if (status == lr_status.LR_OK) return null;
      // lr_last_error is thread-local: read it before anything else can run on this thread.
      return ReaderException(
        readerErrorOf(status),
        nativeString(b.lr_last_error()) ?? '',
      );
    });
    if (refusal != null) {
      tile.fail(refusal);
      return;
    }
    tile._id = id;
    _posting[id] = tile;
  }

  /// Cancels [id] in libreader. Its result still arrives (libreader posts every accepted request once)
  /// and its pixels are freed then.
  void cancelNative(int id) => rootFfiCall('lr_cancel', (b) => b.lr_cancel(id));

  /// Waits for every accepted request's result to arrive and be released, then closes the port. Callers
  /// cancel what is in flight first. Closing earlier would drop results already queued on the port and
  /// leak their pixels.
  Future<void> close() async {
    _closed = true;
    if (_posting.isNotEmpty || _decoding > 0) {
      await (_idle ??= Completer<void>()).future;
    }
    _port.close();
    calloc.free(_request);
    await _freer.close(); // every buffer handed to it is freed
  }

  final _freer = PixelFreer();

  void _onResult(Object? message) {
    // [request_id, status, width, height, stride, pixels_address] (libreader.h).
    final [
      id as int,
      status as int,
      width as int,
      height as int,
      stride as int,
      pixels as int,
    ] = message! as List<Object?>;
    final tile = _posting.remove(id);
    _decoding++;
    var decoding = false;
    try {
      if (tile == null || tile.isDone) return;
      if (status != lr_status.LR_OK.value) {
        tile.fail(
          ReaderException(
            readerErrorOf(lr_status.fromValue(status)),
            'tile render of page ${tile.request.page} failed',
          ),
        );
        return;
      }
      decoding = true;
      _decode(
        pixels,
        width,
        height,
        stride,
      ).then(tile.complete, onError: tile.fail);
    } finally {
      // Whatever went wrong above, the pixels are released and close() is not left waiting.
      if (!decoding) _free(pixels);
    }
  }

  /// Builds a ui.Image straight from libreader's pixels (no copy into the Dart heap), then frees them.
  Future<ui.Image> _decode(
    int pixels,
    int width,
    int height,
    int stride,
  ) async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      final view = Pointer<Uint8>.fromAddress(pixels)
          .asTypedList(stride * height);
      buffer = await ui.ImmutableBuffer.fromUint8List(view);
      descriptor = ui.ImageDescriptor.raw(
        buffer,
        width: width,
        height: height,
        rowBytes: stride,
        pixelFormat: ui.PixelFormat.rgba8888,
      );
      codec = await descriptor.instantiateCodec();
      return (await codec.getNextFrame()).image;
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
      _free(pixels);
    }
  }

  void _free(int pixels) {
    if (pixels != 0) _freer.free(pixels);
    _decoding--;
    if (_posting.isEmpty && _decoding == 0) {
      _idle?.complete();
      _idle = null;
    }
  }
}

/// A tile request and its outcome. Completes once; a late image is disposed.
final class Tile implements TileRequestHandle {
  /// [_onDone] runs once, when the tile completes or fails.
  Tile(this.request, this._router, this._onDone);

  final TileRequest request;
  final TileRouter _router;
  final void Function(Tile) _onDone;
  final _completer = Completer<ui.Image>();
  int? _id;

  bool get isDone => _completer.isCompleted;

  @override
  Future<ui.Image> get image => _completer.future;

  @override
  void cancel() {
    if (isDone) return;
    fail(
      ReaderException(
        ReaderError.cancelled,
        'tile render of page ${request.page} was cancelled',
      ),
    );
    final id =
        _id; // null: refused, or not submitted yet (waiting for a layout)
    if (id != null) _router.cancelNative(id);
  }

  void complete(ui.Image image) {
    if (isDone) {
      image.dispose();
      return;
    }
    _completer.complete(image);
    _onDone(this);
  }

  void fail(Object error, [StackTrace? stack]) {
    if (isDone) return;
    // Nobody has to listen to a cancelled or failed tile: don't report it as an unhandled error.
    _completer.future.ignore();
    _completer.completeError(error, stack);
    _onDone(this);
  }
}

/// Frees tile pixels on a small isolate of its own, in the order they are handed over. Freeing a buffer of
/// several megabytes (a full-width tile) can take over a millisecond (the debug C runtime fills freed memory),
/// too long for the calling (UI) isolate; the helper isolate may be busy laying a book out for seconds.
final class PixelFreer {
  final _waiting = <int>[];
  SendPort? _port;
  Future<void>? _starting;
  Completer<void>? _exited;
  var _closed = false;

  /// Frees [pixels] soon. Never blocks.
  void free(int pixels) {
    final port = _port;
    if (port != null) {
      port.send(pixels);
      return;
    }
    _waiting.add(pixels);
    _starting ??= _start();
  }

  Future<void> _start() async {
    final ready = Completer<SendPort>();
    final replies = RawReceivePort(
      (Object? m) => ready.complete(m! as SendPort),
    );
    final exits = RawReceivePort();
    final exited = _exited = Completer<void>();
    exits.handler = (Object? _) {
      exits.close();
      if (!exited.isCompleted) exited.complete();
    };
    try {
      await Isolate.spawn(
        _freeLoop,
        (replies.sendPort, rootLibraryPath),
        onExit: exits.sendPort,
        debugName: 'reader_ffi pixel freer',
      );
      final port = _port = await ready.future;
      for (final p in _waiting) {
        port.send(p);
      }
      _waiting.clear();
      if (_closed) port.send(null);
    } finally {
      replies.close();
    }
  }

  /// Frees everything handed over so far, then stops the isolate.
  Future<void> close() async {
    _closed = true;
    final starting = _starting;
    if (starting == null) return; // nothing was ever freed
    await starting;
    _port?.send(null);
    await _exited?.future;
  }
}

void _freeLoop((SendPort, String?) args) {
  final (reply, path) = args;
  final b = openLibreader(path);
  final port = RawReceivePort();
  port.handler = (Object? m) {
    if (m is int) {
      b.lr_free_pixels(m);
    } else {
      port.close(); // the isolate exits
    }
  };
  reply.send(port.sendPort);
}
