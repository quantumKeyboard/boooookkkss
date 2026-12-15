// Helpers for the Phase 6 integration tests: a real WordNet database built from the builder's tiny sample, and a local
// HTTP server that serves it (a damaged copy first, so the checksum error shows, then the good file).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dictionary/builder.dart';
import 'package:dictionary/dictionary.dart';

import 'wordnet_sample.dart';

/// The sample database and its `.gz`, built in [dir].
final class SampleDb {
  SampleDb._(this.db, this.gz, this.sha256, this.size);

  final File db;
  final Uint8List gz;
  final String sha256;
  int get gzSize => size;
  final int size;

  static Future<SampleDb> build(Directory dir) async {
    final dict = Directory('${dir.path}/dict')..createSync(recursive: true);
    wordnetSampleFiles.forEach((name, text) {
      File('${dict.path}/$name').writeAsStringSync(text);
    });
    final db = File('${dir.path}/wordnet-sample.db');
    await buildWordNetDb(
      wordnetDict: dict,
      output: db,
      licenseText: 'WordNet sample licence (integration test)',
    );
    final gz = Uint8List.fromList(gzip.encode(db.readAsBytesSync()));
    return SampleDb._(db, gz, sha256Of(gz), gz.length);
  }

  /// A manifest pointing at [server].
  WordNetManifest manifest(FlakyServer server) =>
      WordNetManifest(url: server.url, sha256: sha256, size: size);
}

String sha256Of(List<int> bytes) => sha256.convert(bytes).toString();

/// Serves [good] on `/wordnet.db.gz`; the first [damaged] requests get the same bytes with one byte changed.
final class FlakyServer {
  FlakyServer._(this._server, this.good, this.damaged);

  final HttpServer _server;
  final Uint8List good;
  int damaged;
  var requests = 0;

  String get url => 'http://127.0.0.1:${_server.port}/wordnet.db.gz';

  static Future<FlakyServer> start(Uint8List good, {int damaged = 1}) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final me = FlakyServer._(server, good, damaged);
    server.listen((request) async {
      me.requests++;
      final bytes = Uint8List.fromList(good);
      if (me.requests <= me.damaged) bytes[bytes.length ~/ 2] ^= 0xFF;
      request.response
        ..statusCode = 200
        ..headers.contentLength = bytes.length
        ..add(bytes);
      await request.response.close();
    });
    return me;
  }

  Future<void> close() => _server.close(force: true);
}
