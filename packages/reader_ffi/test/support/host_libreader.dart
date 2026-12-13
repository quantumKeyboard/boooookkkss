import 'dart:io';

/// Repository root (this package lives at `packages/reader_ffi`).
final Directory repoRoot = Directory.current.parent.parent;

/// The fixture corpus.
final Directory fixturesDir = Directory('${repoRoot.path}/fixtures');

/// Builds the shipped (non-test) configuration of libreader for the host and returns the DLL path.
///
/// `flutter test` does not build plugin native code, and `native/libreader/build` holds the C test
/// build (`LR_TEST_POST`, which routes posts to a C hook instead of Dart). So the Dart tests configure
/// their own build directory, `packages/reader_ffi/build/libreader-host` (git-ignored). Fails loudly.
///
/// [counting] builds the test configuration instead (`build/libreader-counting`): it also exports
/// `lr_test_get_counts` (live pixel buffers, jobs, docs) and, with no C hook installed, posts to Dart
/// exactly like the shipped library. Each configuration has its own directory because test files run
/// in parallel.
Future<String> buildHostLibreader({bool counting = false}) async {
  if (!Platform.isWindows) {
    throw UnsupportedError('reader_ffi host tests run on Windows only');
  }
  final source = '${repoRoot.path}/native/libreader';
  final build =
      '${Directory.current.path}/build/'
      '${counting ? 'libreader-counting' : 'libreader-host'}';
  await _run('cmake', [
    '-S',
    source,
    '-B',
    build,
    '-DLR_BUILD_TESTS=${counting ? 'ON' : 'OFF'}',
  ]);
  await _run('cmake', [
    '--build',
    build,
    '--config',
    'Release',
    '--target',
    'libreader',
  ]);
  final dll = File('$build/Release/libreader.dll');
  if (!dll.existsSync()) {
    throw StateError('libreader build succeeded but ${dll.path} is missing');
  }
  return dll.absolute.path;
}

Future<void> _run(String exe, List<String> args) async {
  final r = await Process.run(exe, args);
  if (r.exitCode != 0) {
    throw StateError(
      '$exe ${args.join(' ')} failed (${r.exitCode}):\n${r.stdout}\n${r.stderr}',
    );
  }
}
