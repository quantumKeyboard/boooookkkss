import 'dart:io';

/// Repository root (this package lives at `packages/reader_ffi`).
final Directory repoRoot = Directory.current.parent.parent;

/// The fixture corpus.
final Directory fixturesDir = Directory('${repoRoot.path}/fixtures');

/// The root-FFI budget (`debugRootFfiBudget`) for suites that drive an engine. Root calls take ~5–20 µs,
/// but the 1 ms wall-clock budget trips when the OS preempts the thread while other test files load the
/// CPU in parallel; the report lands in setUpAll's zone (the engine's) and fails the suite at random. This
/// still catches a call that really blocks (open, render); root_ffi_test and render_test's zone test cover
/// the 1 ms mechanism itself.
const hostTestRootFfiBudget = Duration(milliseconds: 50);

/// Builds the shipped (non-test) configuration of libreader for the host and returns the DLL path.
///
/// `flutter test` does not build plugin native code, and `native/libreader/build` holds the C test
/// build (`LR_TEST_POST`, which routes posts to a C hook instead of Dart). So the Dart tests configure
/// their own build directory, `packages/reader_ffi/build/libreader-host` (git-ignored). Fails loudly.
///
/// [counting] builds the test configuration instead (`build/libreader-counting`): it also exports
/// `lr_test_get_counts` (live pixel buffers, jobs, docs) and, with no C hook installed, posts to Dart
/// exactly like the shipped library. Each configuration has its own directory, and test files run in
/// parallel (each in its own process), so a build holds an exclusive lock on `<build>.lock` while it runs.
Future<String> buildHostLibreader({bool counting = false}) async {
  if (!Platform.isWindows) {
    throw UnsupportedError('reader_ffi host tests run on Windows only');
  }
  final build =
      '${Directory.current.path}/build/'
      '${counting ? 'libreader-counting' : 'libreader-host'}';
  Directory('${Directory.current.path}/build').createSync(recursive: true);
  final lock = await File('$build.lock').open(mode: FileMode.append);
  try {
    await lock.lock(FileLock.blockingExclusive);
    return await _build(build, counting);
  } finally {
    await lock.close(); // releases the lock
  }
}

Future<String> _build(String build, bool counting) async {
  final source = '${repoRoot.path}/native/libreader';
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
