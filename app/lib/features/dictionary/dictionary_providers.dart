import 'dart:async';
import 'dart:io';

import 'package:dictionary/dictionary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reader/reader_providers.dart';

/// Where the Windows build puts the database next to the executable (`data/wordnet/`); null on other platforms.
/// The parameters let tests ask about any platform.
File? bundledDictionaryFile({String? executable, bool? windows}) {
  if (!(windows ?? Platform.isWindows)) return null;
  final exe = (executable ?? Platform.resolvedExecutable).replaceAll(r'\', '/');
  final dir = exe.substring(0, exe.lastIndexOf('/'));
  return File('$dir/data/wordnet/wordnet-3.0.db');
}

/// The store that finds, downloads and verifies the WordNet database (docs/modules/dictionary.md).
final dictionaryStoreProvider = FutureProvider<DictionaryStore>((ref) async {
  final dir = await ref.watch(appSupportDirProvider.future);
  return FileDictionaryStore(
    installDir: Directory('$dir/wordnet'),
    bundledDb: bundledDictionaryFile(),
  );
});

/// The store's status now and after every change. It subscribes before reading the current status, so no change is
/// missed in between, and stops with [ref].
Stream<DictionaryStatus> _watchStatus(DictionaryStore store, Ref ref) {
  final out = StreamController<DictionaryStatus>();
  var changed = false;
  final sub = store.changes.listen((s) {
    changed = true;
    if (!out.isClosed) out.add(s);
  });
  ref.onDispose(() {
    sub.cancel();
    out.close();
  });
  store.status().then((initial) {
    if (!changed && !out.isClosed) out.add(initial);
  });
  return out.stream;
}

/// The database's status, live: not installed, downloading (with progress), ready, failed.
final dictionaryStatusProvider = StreamProvider<DictionaryStatus>((ref) async* {
  final store = await ref.watch(dictionaryStoreProvider.future);
  yield* _watchStatus(store, ref);
});

/// The path of the ready database, or null; emits only when that changes (download progress does not).
final _readyPathProvider = StreamProvider<String?>((ref) async* {
  final store = await ref.watch(dictionaryStoreProvider.future);
  String? last = '\u0000';
  await for (final s in _watchStatus(store, ref)) {
    final path = s is Ready ? s.path : null;
    if (path != last) {
      last = path;
      yield path;
    }
  }
});

/// The dictionary, or null while no database is ready. It reopens only when the ready database changes; all SQLite
/// work runs in the dictionary's worker isolate.
final dictionaryProvider = FutureProvider<Dictionary?>((ref) async {
  final store = await ref.watch(dictionaryStoreProvider.future);
  final path = await ref.watch(_readyPathProvider.future);
  if (path == null) return null;
  final dictionary = await store.open();
  ref.onDispose(() => dictionary.close());
  return dictionary;
});

/// Starts the download and install; the returned future completes when it is done, or throws
/// [DictionaryDownloadFailed] (the status then says why). Progress is in [dictionaryStatusProvider].
final dictionaryInstallProvider = Provider<Future<void> Function()>(
  (ref) =>
      () async => (await ref.read(dictionaryStoreProvider.future)).install(),
);
