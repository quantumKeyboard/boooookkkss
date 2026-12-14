import 'dart:io';
import 'dart:isolate';

import 'package:data/data.dart';
import 'package:file_selector/file_selector.dart';

/// Where exported Markdown files go (docs/modules/annotations.md "Export"). Windows: a folder on disk; Android: a SAF
/// tree (T514).
abstract interface class ExportTarget {
  /// What the owner sees ("D:/Notes/Books").
  String get label;

  /// Writes [content] as [fileName] in the folder, replacing it: never leaves a half-written file. Off the UI isolate.
  Future<void> write(String fileName, String content);
}

/// The export folder, picked once and remembered in [SettingsKeys.annotationsExportFolder].
abstract interface class ExportFolder {
  /// The remembered folder, or null when none was picked yet.
  Future<ExportTarget?> current();

  /// Asks for a folder and remembers it; null when cancelled.
  Future<ExportTarget?> pick();
}

/// A folder on disk (Windows and any plain path).
final class DirectoryExportTarget implements ExportTarget {
  DirectoryExportTarget(this.path);

  final String path;

  @override
  String get label => path;

  @override
  Future<void> write(String fileName, String content) {
    final dir = path;
    return Isolate.run(() => _writeAtomically(dir, fileName, content));
  }
}

void _writeAtomically(String dir, String fileName, String content) {
  Directory(dir).createSync(recursive: true);
  final file = File('$dir${Platform.pathSeparator}$fileName');
  final temp = File('${file.path}.tmp');
  temp.writeAsStringSync(content, flush: true);
  temp.renameSync(file.path);
}

/// The desktop folder: `file_selector`'s folder picker, stored as a path.
final class DesktopExportFolder implements ExportFolder {
  DesktopExportFolder({
    required this.settings,
    Future<String?> Function()? pickDirectory,
  }) : _pick = pickDirectory ?? getDirectoryPath;

  final SettingsRepo settings;
  final Future<String?> Function() _pick;

  @override
  Future<ExportTarget?> current() async {
    final path = await settings.get(SettingsKeys.annotationsExportFolder);
    return path == null || path.isEmpty ? null : DirectoryExportTarget(path);
  }

  @override
  Future<ExportTarget?> pick() async {
    final path = await _pick();
    if (path == null || path.isEmpty) return null;
    await settings.put(SettingsKeys.annotationsExportFolder, path);
    return DirectoryExportTarget(path);
  }
}
