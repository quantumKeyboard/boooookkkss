import 'bindings.g.dart';
import 'native_library.dart';

/// The longest a libreader call made on the calling (UI) isolate may take before a debug assertion fails.
const rootFfiBudget = Duration(milliseconds: 1);

LibReaderBindings? _rootBindings;
String? _rootLibraryPath;

/// Selects the library [rootFfiCall] uses; the engine sets it in `start`.
void configureRootFfi(String? libraryPath) {
  if (_rootBindings != null && libraryPath == _rootLibraryPath) return;
  _rootLibraryPath = libraryPath;
  _rootBindings = null;
}

/// The only way to call libreader outside the helper isolate. Meant for calls that never block
/// (`lr_render_tile_async`, `lr_cancel`, `lr_free_pixels`): in debug builds it throws an
/// [AssertionError] when [call] takes longer than [rootFfiBudget].
T rootFfiCall<T>(String label, T Function(LibReaderBindings b) call) {
  final b = _rootBindings ??= openLibreader(_rootLibraryPath);
  return debugTimedRootCall(label, () => call(b));
}

/// Runs [call]; in debug builds throws an [AssertionError] if it took longer than [budget].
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
      throw AssertionError(
        'reader_ffi: $label blocked the calling isolate for '
        '${took.inMicroseconds} µs (budget ${budget.inMicroseconds} µs). '
        'Run it on the helper isolate.',
      );
    }
    return true;
  }());
  return result;
}
