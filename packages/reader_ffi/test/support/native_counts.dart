import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// Mirrors `lr_test_counts` (native/libreader/src/lr_test_api.h; test builds only).
final class _Counts extends Struct {
  @Int64()
  external int mupdfBlocks;
  @Int64()
  external int mupdfFtBlocks;
  @Int64()
  external int pixelBuffers;
  @Int64()
  external int jobs;
  @Int64()
  external int docs;
  @Int64()
  external int textBuffers;
}

/// What libreader holds right now, as counted by its test build.
typedef NativeCounts = ({
  int pixelBuffers,
  int jobs,
  int docs,
  int textBuffers,
});

/// Reads the live counters of the counting libreader at [dllPath] (see `buildHostLibreader`).
final class NativeCounter {
  NativeCounter(String dllPath)
    : _get = DynamicLibrary.open(dllPath)
          .lookupFunction<
            Void Function(Pointer<_Counts>),
            void Function(Pointer<_Counts>)
          >('lr_test_get_counts');

  final void Function(Pointer<_Counts>) _get;

  NativeCounts read() => using((arena) {
    final c = arena<_Counts>();
    _get(c);
    return (
      pixelBuffers: c.ref.pixelBuffers,
      jobs: c.ref.jobs,
      docs: c.ref.docs,
      textBuffers: c.ref.textBuffers,
    );
  });

  /// Waits (up to [timeout]) for the counts to become [expected]; returns the last reading. Results still
  /// on their way to Dart are released asynchronously, so a leak-free state is reached, not instant.
  Future<NativeCounts> settle(
    NativeCounts expected, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final watch = Stopwatch()..start();
    var now = read();
    while (now != expected && watch.elapsed < timeout) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      now = read();
    }
    return now;
  }
}
