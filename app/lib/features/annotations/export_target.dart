import 'dart:io';
import 'dart:isolate';

import 'package:data/data.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';

/// Where exported Markdown files go (docs/modules/annotations.md "Export"). Windows: a folder on disk; Android: a SAF
/// tree (T514).
abstract interface class ExportTarget {
  /// What the owner sees ("D:/Notes/Books").
  String get label;

  /// Writes [content] as [fileName] in the folder, replacing it. Off the UI isolate. On disk a temp file is renamed
  /// over it (never half-written); SAF has no rename-over, so there the file is truncated and rewritten.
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

/// Android: a Storage Access Framework tree with a persisted read+write grant (channel `boooookkkss/saf`); the tree
/// URI is stored in [SettingsKeys.annotationsExportFolder]. Files are written by the native `SafExport` on its own
/// thread.
final class SafExportFolder implements ExportFolder {
  SafExportFolder({required this.settings, MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('boooookkkss/saf');

  final SettingsRepo settings;
  final MethodChannel _channel;

  @override
  Future<ExportTarget?> current() async {
    final uri = await settings.get(SettingsKeys.annotationsExportFolder);
    if (uri == null || !uri.startsWith('content://')) return null;
    final granted = await _channel.invokeMethod<bool>('hasWriteGrant', {
      'uri': uri,
    });
    return granted == true ? SafExportTarget(uri, channel: _channel) : null;
  }

  @override
  Future<ExportTarget?> pick() async {
    final picked = await _channel.invokeMapMethod<String, String>('pickTree', {
      'write': true,
    });
    final uri = picked?['uri'];
    if (uri == null) return null;
    await settings.put(SettingsKeys.annotationsExportFolder, uri);
    return SafExportTarget(uri, channel: _channel);
  }
}

final class SafExportTarget implements ExportTarget {
  SafExportTarget(this.uri, {MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('boooookkkss/saf');

  final String uri;
  final MethodChannel _channel;

  /// "primary:Documents/Vault" → "Documents/Vault".
  @override
  String get label {
    final i = uri.indexOf('/tree/');
    if (i < 0) return uri;
    final id = Uri.decodeComponent(uri.substring(i + 6).split('/').first);
    final colon = id.indexOf(':');
    final path = colon < 0 ? id : id.substring(colon + 1);
    return path.isEmpty ? 'Storage' : path;
  }

  @override
  Future<void> write(String fileName, String content) =>
      _channel.invokeMethod<void>('writeFile', {
        'uri': uri,
        'name': fileName,
        'content': content,
      });
}
