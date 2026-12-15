// Builds the WordNet SQLite database. Run it through `dart run tool/build_wordnet_db.dart` from the repo root.
//   --src <dir>    a WordNet 3.0 `dict/` directory
//   --download     fetch the official WordNet 3.0 tarball (checksum pinned below) instead of --src
//   --out <file>   output database (default: build/wordnet/wordnet-3.0.db under the repo root); `<out>.gz` is written too
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dictionary/builder.dart';

const _tarballUrl = 'https://wordnetcode.princeton.edu/3.0/WordNet-3.0.tar.gz';

/// Stamped into `meta.built`. A fixed value keeps the database (and its .gz) byte-identical between builds, so the
/// checksum in `WordNetManifest` stays valid; change it together with any change of schema or data.
final _builtStamp = DateTime.utc(2026, 12, 15);
const _tarballSha256 =
    '640db279c949a88f61f851dd54ebbb22d003f8b90b85267042ef85a3781d3a52';

Future<void> main(List<String> args) async {
  String? src;
  String? out;
  var download = false;
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--src':
        src = args[++i];
      case '--out':
        out = args[++i];
      case '--download':
        download = true;
      default:
        _usage('unknown argument ${args[i]}');
    }
  }
  if (download == (src != null)) {
    _usage('give exactly one of --src <dir> and --download');
  }
  if (out == null) {
    _usage('--out <file> is required (the tool/ wrapper supplies a default)');
  }

  final licenseFile = File.fromUri(
    Platform.script.resolve('../assets/WORDNET-LICENSE'),
  );
  if (!licenseFile.existsSync()) {
    _usage('licence file missing: ${licenseFile.path}');
  }
  final license = licenseFile.readAsStringSync();

  Directory? temp;
  try {
    String? sourceSha;
    late Directory dict;
    if (download) {
      temp = Directory.systemTemp.createTempSync('wordnet_src_');
      final tarball = File('${temp.path}/WordNet-3.0.tar.gz');
      stdout.writeln('Downloading $_tarballUrl');
      await _fetch(Uri.parse(_tarballUrl), tarball);
      sourceSha = (await sha256.bind(tarball.openRead()).first).toString();
      if (sourceSha != _tarballSha256) {
        throw StateError(
          'tarball sha256 $sourceSha does not match the pinned $_tarballSha256',
        );
      }
      final r = await Process.run('tar', [
        '-xzf',
        tarball.path,
        '-C',
        temp.path,
      ]);
      if (r.exitCode != 0) throw StateError('tar failed: ${r.stderr}');
      dict = Directory('${temp.path}/WordNet-3.0/dict');
      final shipped = File('${temp.path}/WordNet-3.0/LICENSE')
          .readAsStringSync();
      if (shipped != license) {
        throw StateError(
          'WordNet 3.0 LICENSE differs from packages/dictionary/assets/WORDNET-LICENSE; review it',
        );
      }
    } else {
      dict = Directory(src!);
    }
    final output = File(out);
    final watch = Stopwatch()..start();
    await buildWordNetDb(
      wordnetDict: dict,
      output: output,
      licenseText: license,
      sourceSha256: sourceSha,
      now: _builtStamp,
    );
    final gz = File('${output.path}.gz');
    gz.writeAsBytesSync(GZipCodec(level: 9).encode(output.readAsBytesSync()));
    stdout
      ..writeln('Built in ${watch.elapsed.inSeconds} s')
      ..writeln(
        '${output.path}  ${_mb(output.lengthSync())} MB  sha256 ${await _sha(output)}',
      )
      ..writeln(
        '${gz.path}  ${_mb(gz.lengthSync())} MB  sha256 ${await _sha(gz)}',
      );
  } finally {
    temp?.deleteSync(recursive: true);
  }
}

String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

Future<String> _sha(File f) async =>
    (await sha256.bind(f.openRead()).first).toString();

Future<void> _fetch(Uri url, File to) async {
  final client = HttpClient();
  try {
    final res = await (await client.getUrl(url)).close();
    if (res.statusCode != 200) {
      throw StateError('GET $url -> ${res.statusCode}');
    }
    await res.pipe(to.openWrite());
  } finally {
    client.close();
  }
}

Never _usage(String why) {
  stderr.writeln(
    '$why\nusage: dart run tool/build_wordnet_db.dart (--src <dict dir> | --download) [--out <file>]',
  );
  exit(64);
}
