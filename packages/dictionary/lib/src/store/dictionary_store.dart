import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import '../dictionary/models.dart';
import 'manifest.dart';
import 'status.dart';

/// Finds the WordNet database and, where it is not bundled, downloads it.
abstract interface class DictionaryStore {
  Future<DictionaryStatus> status();

  /// The status after every change (download progress, ready, failed, removed).
  Stream<DictionaryStatus> get changes;

  /// Downloads, verifies and installs the database; does nothing when one is ready. Joins a running install.
  /// Throws [DictionaryDownloadFailed]; nothing half-installed is ever left or opened.
  Future<void> install({void Function(int received, int? total)? onProgress});

  /// The dictionary over the ready database; throws [DictionaryUnavailable] when there is none.
  Future<Dictionary> open();

  /// Deletes the downloaded copy (never the bundled one).
  Future<void> remove();
}

const _installedName = 'wordnet-3.0.db';

/// A [DictionaryStore] over directories: a downloadable copy in [installDir] and an optional read-only [bundledDb].
final class FileDictionaryStore implements DictionaryStore {
  FileDictionaryStore({
    required this.installDir,
    this.bundledDb,
    this.manifest = WordNetManifest.current,
    HttpClient Function()? httpClient,
  }) : _httpClient = httpClient ?? HttpClient.new;

  final Directory installDir;
  final File? bundledDb;
  final WordNetManifest manifest;
  final HttpClient Function() _httpClient;

  final _changes = StreamController<DictionaryStatus>.broadcast();
  Future<void>? _installing;
  Downloading? _progress;
  Failed? _failure;
  final _validated = <String, bool>{};

  File get _installed =>
      File('${installDir.path}${Platform.pathSeparator}$_installedName');

  @override
  Stream<DictionaryStatus> get changes => _changes.stream;

  Future<bool> _valid(File f) async {
    if (!f.existsSync()) return false;
    final st = f.statSync();
    final key = '${f.path}|${st.size}|${st.modified.microsecondsSinceEpoch}';
    final known = _validated[key];
    if (known != null) return known;
    final path = f.path;
    final ok = await Isolate.run(() => isWordNetDb(path));
    _validated[key] = ok;
    return ok;
  }

  @override
  Future<DictionaryStatus> status() async {
    final progress = _progress;
    if (progress != null) return progress;
    if (await _valid(_installed)) return Ready(_installed.path, bundled: false);
    final bundled = bundledDb;
    if (bundled != null && await _valid(bundled)) {
      return Ready(bundled.path, bundled: true);
    }
    return _failure ?? const NotInstalled();
  }

  Future<void> _emit() async {
    if (!_changes.isClosed) _changes.add(await status());
  }

  @override
  Future<void> install({void Function(int received, int? total)? onProgress}) {
    final running = _installing;
    if (running != null) return running;
    final done = _install(onProgress).whenComplete(() => _installing = null);
    return _installing = done;
  }

  Future<void> _install(void Function(int, int?)? onProgress) async {
    if (await status() is Ready) return;
    _failure = null;
    final gzPart = File('${_installed.path}.gz.part');
    final dbPart = File('${_installed.path}.part');
    try {
      installDir.createSync(recursive: true);
      _progress = Downloading(0, manifest.size);
      await _emit();
      await _download(gzPart, onProgress);
      final gzPath = gzPart.path;
      final dbPath = dbPart.path;
      try {
        await Isolate.run(() => _gunzip(gzPath, dbPath));
      } on FormatException catch (e) {
        throw DictionaryDownloadFailed('corrupt', e.message);
      }
      if (!await _valid(dbPart)) {
        throw const DictionaryDownloadFailed(
          'corrupt',
          'not a WordNet database',
        );
      }
      if (_installed.existsSync()) _installed.deleteSync();
      dbPart.renameSync(_installed.path);
      _progress = null;
      await _emit();
    } on FileSystemException catch (e) {
      _fail(DictionaryDownloadFailed('disk', e.message));
    } on DictionaryDownloadFailed catch (e) {
      _fail(e);
    } finally {
      for (final f in [gzPart, dbPart]) {
        if (f.existsSync()) f.deleteSync();
      }
      if (_progress != null) {
        _progress = null;
        await _emit();
      }
    }
  }

  Never _fail(DictionaryDownloadFailed e) {
    _failure = Failed(e.reason, e.detail);
    throw e;
  }

  Future<void> _download(
    File part,
    void Function(int, int?)? onProgress,
  ) async {
    final client = _httpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    IOSink? sink;
    try {
      final req = await client.getUrl(Uri.parse(manifest.url));
      final res = await req.close();
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw DictionaryDownloadFailed(
          'network',
          'GET ${manifest.url} -> ${res.statusCode}',
        );
      }
      final total = res.contentLength >= 0 ? res.contentLength : manifest.size;
      sink = part.openWrite();
      var received = 0;
      await for (final chunk in res.timeout(const Duration(seconds: 30))) {
        received += chunk.length;
        if (received > manifest.size + (1 << 20)) {
          throw const DictionaryDownloadFailed(
            'checksum',
            'larger than expected',
          );
        }
        sink.add(chunk);
        onProgress?.call(received, total);
        _progress = Downloading(received, total);
        await _emit();
      }
      await sink.close();
      sink = null;
      final digest = await sha256.bind(part.openRead()).first;
      if (digest.toString() != manifest.sha256) {
        throw DictionaryDownloadFailed(
          'checksum',
          'sha256 $digest, expected ${manifest.sha256}',
        );
      }
    } on SocketException catch (e) {
      throw DictionaryDownloadFailed('network', e.message);
    } on HttpException catch (e) {
      throw DictionaryDownloadFailed('network', e.message);
    } on TimeoutException {
      throw const DictionaryDownloadFailed('network', 'timed out');
    } on HandshakeException catch (e) {
      throw DictionaryDownloadFailed('network', e.message);
    } finally {
      try {
        await sink?.close();
      } on Object {
        // closing a failed sink: the original error is the one that matters
      }
      client.close(force: true);
    }
  }

  @override
  Future<Dictionary> open() async {
    final st = await status();
    if (st is! Ready) throw const DictionaryUnavailable();
    return Dictionary.open(File(st.path));
  }

  @override
  Future<void> remove() async {
    _failure = null;
    for (final f in [
      _installed,
      File('${_installed.path}.part'),
      File('${_installed.path}.gz.part'),
    ]) {
      if (f.existsSync()) f.deleteSync();
    }
    await _emit();
  }
}

Future<void> _gunzip(String from, String to) async {
  await gzip.decoder.bind(File(from).openRead()).pipe(File(to).openWrite());
}

/// Whether [path] is a WordNet database of the schema this code reads. Opens it, so call it off the UI isolate.
bool isWordNetDb(String path) {
  Database? db;
  try {
    db = sqlite3.open(path, mode: OpenMode.readOnly);
    final r = db.select("SELECT value FROM meta WHERE key = 'schema'");
    return r.isNotEmpty && r.first['value'] == '1';
  } on Object {
    return false;
  } finally {
    db?.close();
  }
}
