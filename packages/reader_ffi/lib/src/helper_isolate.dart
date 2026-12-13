import 'dart:async';
import 'dart:isolate';

import 'bindings.g.dart';
import 'native_library.dart';

/// A long-lived isolate that makes every blocking libreader call, one at a time, in submission order.
///
/// FIFO order is what makes `close` safe: libreader forbids `lr_doc_close` concurrently with other calls on
/// the same document, and a close queued here runs only after everything queued before it.
/// Tasks are closures sent to the helper (same isolate group), so they must capture only sendable values
/// (ints, strings, records of those) — build them in top-level functions, never in methods.
final class HelperIsolate {
  HelperIsolate._(this._responses, this._exits, this._commands);

  final RawReceivePort _responses;
  final RawReceivePort _exits;
  final SendPort _commands;
  final _pending = <int, _Pending>{};
  var _nextId = 0;
  var _stopped = false;

  /// Spawns the helper; it loads libreader from [libraryPath] (or the default name) on first use.
  static Future<HelperIsolate> spawn(String? libraryPath) async {
    final responses = RawReceivePort(null, 'reader_ffi helper responses');
    final exits = RawReceivePort(null, 'reader_ffi helper exit');
    final ready = Completer<SendPort>();
    responses.handler = (Object? m) => ready.complete(m! as SendPort);
    exits.handler = (Object? _) {
      if (!ready.isCompleted) {
        ready.completeError(StateError('reader_ffi helper isolate died'));
      }
    };
    try {
      await Isolate.spawn(
        _helperMain,
        (responses.sendPort, libraryPath),
        debugName: 'reader_ffi helper',
        onExit: exits.sendPort,
      );
    } catch (_) {
      responses.close();
      exits.close();
      rethrow;
    }
    final SendPort commands;
    try {
      commands = await ready.future;
    } catch (_) {
      responses.close();
      exits.close();
      rethrow;
    }
    final helper = HelperIsolate._(responses, exits, commands);
    responses.handler = helper._onResponse;
    exits.handler = helper._onExit;
    return helper;
  }

  /// Runs [task] on the helper. Completes with its result, or with what it threw.
  Future<T> run<T>(T Function() task) {
    if (_stopped) {
      return Future.error(StateError('reader_ffi helper isolate is stopped'));
    }
    final id = _nextId++;
    final completer = Completer<T>();
    _pending[id] = _Pending(
      (v) => completer.complete(v as T),
      completer.completeError,
    );
    try {
      _commands.send((id, task));
    } catch (e, st) {
      // The closure captured something unsendable (a port, `this` of a stateful object, …).
      _pending.remove(id);
      return Future.error(e, st);
    }
    return completer.future;
  }

  /// Lets queued tasks finish, then ends the isolate. Later [run]s fail with [StateError].
  Future<void> stop() async {
    if (_stopped) return;
    final drained = run<void>(() {});
    _stopped = true;
    await drained;
    _commands.send(null);
    _responses.close();
    _exits.close();
  }

  void _onResponse(Object? message) {
    final (int id, bool ok, Object? value, String? stack) =
        message! as (int, bool, Object?, String?);
    final pending = _pending.remove(id)!;
    if (ok) {
      pending.complete(value);
    } else {
      pending.fail(value!, StackTrace.fromString(stack ?? ''));
    }
  }

  void _onExit(Object? _) {
    _stopped = true;
    _responses.close();
    _exits.close();
    final pending = _pending.values.toList();
    _pending.clear();
    for (final p in pending) {
      p.fail(StateError('reader_ffi helper isolate died'), StackTrace.current);
    }
  }
}

final class _Pending {
  _Pending(this.complete, this.fail);
  final void Function(Object?) complete;
  final void Function(Object, StackTrace) fail;
}

String? _libraryPath;
LibReaderBindings? _bindings;
var _isHelper = false;

/// libreader, as seen from the helper isolate. Only helper tasks may use it.
LibReaderBindings get helperBindings {
  if (!_isHelper) {
    throw StateError('libreader blocking calls must run on the helper isolate');
  }
  return _bindings ??= openLibreader(_libraryPath);
}

/// Whether the current isolate is a reader_ffi helper.
bool get isHelperIsolate => _isHelper;

void _helperMain((SendPort, String?) args) {
  final (reply, path) = args;
  _isHelper = true;
  _libraryPath = path;
  final commands = RawReceivePort(null, 'reader_ffi helper commands');
  commands.handler = (Object? message) {
    if (message == null) {
      commands.close();
      return;
    }
    final (int id, Object? Function() task) =
        message as (int, Object? Function());
    try {
      reply.send((id, true, task(), null));
    } catch (e, st) {
      try {
        reply.send((id, false, e, st.toString()));
      } catch (_) {
        reply.send((id, false, StateError(e.toString()), st.toString()));
      }
    }
  };
  reply.send(commands.sendPort);
}
