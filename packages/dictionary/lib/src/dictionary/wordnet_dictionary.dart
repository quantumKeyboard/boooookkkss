import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:sqlite3/sqlite3.dart';

import 'models.dart';
import 'query.dart';

/// The [Dictionary] over a WordNet SQLite file. A long-lived worker isolate owns the read-only connection; callers
/// talk to it through ports, so no SQLite call ever runs on the caller's isolate.
final class WordNetDictionary implements Dictionary {
  WordNetDictionary._(this._isolate, this._send, this._replies);

  final Isolate _isolate;
  final SendPort _send;
  final ReceivePort _replies;
  final _pending = <int, Completer<Object?>>{};
  var _nextId = 0;
  var _closed = false;

  /// Isolate debug name of the worker (tests check that queries do not run in the caller).
  static const workerName = 'wordnet-dictionary';

  static Future<Dictionary> open(File file) async {
    if (!file.existsSync()) {
      throw DictionaryUnavailable('${file.path} does not exist');
    }
    final handshake = ReceivePort();
    final replies = ReceivePort();
    final isolate = await Isolate.spawn(_worker, (
      handshake.sendPort,
      replies.sendPort,
      file.path,
    ), debugName: workerName);
    final first = await handshake.first;
    handshake.close();
    if (first is String) {
      replies.close();
      isolate.kill(priority: Isolate.immediate);
      throw DictionaryUnavailable(first);
    }
    return WordNetDictionary._(isolate, first as SendPort, replies)._listen();
  }

  WordNetDictionary _listen() {
    _replies.listen((message) {
      final (int id, bool ok, Object? value) = message as (int, bool, Object?);
      final c = _pending.remove(id);
      if (c == null) return;
      ok ? c.complete(value) : c.completeError(StateError('$value'));
    });
    return this;
  }

  Future<T> _call<T>(String op, Object? arg) {
    if (_closed) return Future.error(StateError('The dictionary is closed'));
    final id = _nextId++;
    final c = Completer<Object?>();
    _pending[id] = c;
    _send.send((id, op, arg));
    return c.future.then((v) => v as T);
  }

  @override
  Future<Entry?> lookup(String word) => _call<Entry?>('lookup', word);

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) =>
      _call<Map<String, Set<String>>>('lemmas', words.toSet().toList());

  /// The worker isolate's debug name (for tests).
  Future<String> workerIsolateName() => _call<String>('name', null);

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final c in _pending.values) {
      c.completeError(StateError('The dictionary was closed'));
    }
    _pending.clear();
    _send.send((-1, 'close', null));
    await Future<void>.delayed(Duration.zero);
    _replies.close();
    _isolate.kill(priority: Isolate.beforeNextEvent);
  }
}

void _worker((SendPort, SendPort, String) init) {
  final (handshake, back, path) = init;
  WordNetQuery query;
  try {
    query = WordNetQuery.open(sqlite3.open(path, mode: OpenMode.readOnly));
  } on DictionaryUnavailable catch (e) {
    handshake.send(e.message);
    return;
  } on Object catch (e) {
    handshake.send('cannot open $path: $e');
    return;
  }
  final requests = ReceivePort();
  handshake.send(requests.sendPort);
  requests.listen((message) {
    final (int id, String op, Object? arg) = message as (int, String, Object?);
    if (op == 'close') {
      query.close();
      requests.close();
      return;
    }
    try {
      final Object? value = switch (op) {
        'lookup' => query.lookup(arg! as String),
        'lemmas' => query.lemmas((arg! as List).cast<String>()),
        'name' => Isolate.current.debugName,
        _ => throw StateError('unknown op $op'),
      };
      back.send((id, true, value));
    } on Object catch (e) {
      back.send((id, false, '$e'));
    }
  });
}
