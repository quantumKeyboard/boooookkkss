// Builds the WordNet SQLite database (never committed): see docs/modules/dictionary.md "The WordNet database".
//   dart run tool/build_wordnet_db.dart --download [--out build/wordnet/wordnet-3.0.db]
//   dart run tool/build_wordnet_db.dart --src <WordNet-3.0/dict> [--out <file>]
// A thin wrapper: the real tool lives in packages/dictionary/bin so that sqlite3's native build hook runs for the
// package that depends on it. Relative paths are resolved against the caller's directory first.
import 'dart:io';

Future<void> main(List<String> args) async {
  final root = File.fromUri(Platform.script).parent.parent.path;
  final forwarded = <String>[];
  var hasOut = false;
  for (var i = 0; i < args.length; i++) {
    forwarded.add(args[i]);
    if ((args[i] == '--src' || args[i] == '--out') && i + 1 < args.length) {
      if (args[i] == '--out') hasOut = true;
      forwarded.add(File(args[++i]).absolute.path);
    }
  }
  if (!hasOut) forwarded.addAll(['--out', '$root/build/wordnet/wordnet-3.0.db']);
  final p = await Process.start(
    'dart',
    ['run', 'dictionary:build_wordnet_db', ...forwarded],
    workingDirectory: '$root/packages/dictionary',
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  exit(await p.exitCode);
}
