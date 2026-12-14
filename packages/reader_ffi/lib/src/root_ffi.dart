import 'dart:async';
import 'dart:ffi' show nullptr;

import 'bindings.g.dart';
import 'native_library.dart';

/// The longest a libreader call made on the calling (UI) isolate may take before a debug assertion fails.
const rootFfiBudget = Duration(milliseconds: 1);

/// The budget [rootFfiCall] enforces. Tests may lower it to make every call count as slow.
Duration debugRootFfiBudget = rootFfiBudget;

LibReaderBindings? _rootBindings;
String? _rootLibraryPath;

/// The library [rootFfiCall] loads (null: the default name).
String? get rootLibraryPath => _rootLibraryPath;

/// Selects the library [rootFfiCall] uses; the engine sets it in `start`.
void configureRootFfi(String? libraryPath) {
  if (_rootBindings != null && libraryPath == _rootLibraryPath) return;
  _rootLibraryPath = libraryPath;
  _rootBindings = null;
}

/// The only way to call libreader outside the helper isolate. Meant for calls that never block
/// (`lr_render_tile_async`, `lr_cancel`, `lr_free_pixels`): in debug builds it reports an
/// [AssertionError] when [call] takes longer than [rootFfiBudget] (see [debugTimedRootCall]).
T rootFfiCall<T>(String label, T Function(LibReaderBindings b) call) {
  final b = _rootBindings ??= openLibreader(_rootLibraryPath);
  return debugTimedRootCall(label, () => call(b), budget: debugRootFfiBudget);
}

/// Opens the library and resolves the symbols [rootFfiCall] is meant for, untimed: the first call of a
/// binding pays for a lazy symbol lookup that must not count against the budget.
void warmUpRootFfi() {
  final b = _rootBindings ??= openLibreader(_rootLibraryPath);
  b.lr_free_pixels(0); // no-op
  b.lr_cancel(0); // ids start at 1
  b.lr_render_tile_async(nullptr, nullptr, 0, 0); // refused: LR_E_ARG
  b.lr_last_error();
}

/// Runs [call] and returns its result. In debug builds, if it took longer than [budget], also reports an
/// [AssertionError] to the current zone (a test failure; the app's uncaught-error handler). It is not
/// thrown: the native call has already taken effect, and the caller must still record that.
T debugTimedRootCall<T>(
  String label,
  T Function() call, {
  Duration budget = rootFfiBudget,
}) {
  Stopwatch? watch;
  assert(() {
    watch = Stopwatch()..start();
    return true;
  }());
  final result = call();
  assert(() {
    final took = watch!.elapsed;
    if (took > budget) {
      Zone.current.handleUncaughtError(
        AssertionError(
          'reader_ffi: $label blocked the calling isolate for '
          '${took.inMicroseconds} µs (budget ${budget.inMicroseconds} µs). '
          'Run it on the helper isolate.',
        ),
        StackTrace.current,
      );
    }
    return true;
  }());
  return result;
}
