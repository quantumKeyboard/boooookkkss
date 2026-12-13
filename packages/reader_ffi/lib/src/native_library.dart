import 'dart:ffi';
import 'dart:io';

import 'bindings.g.dart';

/// Overrides where libreader is loaded from (not exported). Tests point it at a host build; apps leave it
/// null and get the library the plugin bundles (`libreader.dll` next to the exe, `libreader.so` in the APK).
/// Read by `ReaderEngine.start`.
String? debugLibreaderPath;

/// Opens libreader from [path], or from the platform's default name.
LibReaderBindings openLibreader(String? path) {
  final name = path ?? (Platform.isWindows ? 'libreader.dll' : 'libreader.so');
  return LibReaderBindings(DynamicLibrary.open(name));
}
