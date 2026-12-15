import 'dart:io';
import 'dart:isolate';

import 'package:data/data.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';

import '../notes/notes_settings.dart';

/// Where exported Markdown files go (docs/modules/annotations.md "Export"). Windows: a folder on disk; Android: a SAF
/// tree (T514).
abstract interface class ExportTarget {
  /// What the owner sees ("D:/Notes/Books").
  String get label;

  /// Writes [content] as [fileName] in the folder, replacing it. Off the UI isolate. On disk a temp file is renamed
  /// over it (never half-written); SAF has no rename-over, so there the file is truncated and rewritten.
  Future<void> write(String fileName, String content);

  /// The folder [name] inside this one, created when missing.
  Future<ExportTarget> subfolder(String name);

  /// The names of the files directly in the folder (not folders, not half-written temp files), in no set order.
  Future<List<String>> list();

  /// The text of [name], or null when there is no such file.
  Future<String?> read(String name);

  /// Deletes [name]; nothing happens when there is no such file.
  Future<void> delete(String name);
}

/// The notes folder, picked once and remembered in [SettingsKeys.notesFolder].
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

  @override
  Future<ExportTarget> subfolder(String name) async {
    final child = '$path${Platform.pathSeparator}$name';
    await Isolate.run(() => Directory(child).createSync(recursive: true));
    return DirectoryExportTarget(child);
  }

  @override
  Future<List<String>> list() {
    final dir = path;
    return Isolate.run(() {
      final d = Directory(dir);
      if (!d.existsSync()) return const <String>[];
      return [
        for (final e in d.listSync(followLinks: false))
          if (e is File && !e.path.endsWith('.tmp')) e.uri.pathSegments.last,
      ];
    });
  }

  @override
  Future<String?> read(String name) {
    final file = '$path${Platform.pathSeparator}$name';
    return Isolate.run(() {
      final f = File(file);
      return f.existsSync() ? f.readAsStringSync() : null;
    });
  }

  @override
  Future<void> delete(String name) {
    final file = '$path${Platform.pathSeparator}$name';
    return Isolate.run(() {
      final f = File(file);
      if (f.existsSync()) f.deleteSync();
    });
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
    required SettingsRepo settings,
    Future<String?> Function()? pickDirectory,
  }) : settings = NotesSettings(settings),
       _pick = pickDirectory ?? getDirectoryPath;

  final NotesSettings settings;
  final Future<String?> Function() _pick;

  @override
  Future<ExportTarget?> current() async {
    final path = await settings.folder();
    return path == null ? null : DirectoryExportTarget(path);
  }

  @override
  Future<ExportTarget?> pick() async {
    final path = await _pick();
    if (path == null || path.isEmpty) return null;
    await settings.setFolder(path);
    return DirectoryExportTarget(path);
  }
}

/// Android: a Storage Access Framework tree with a persisted read+write grant (channel `boooookkkss/saf`); the tree
/// URI is stored in [SettingsKeys.notesFolder]. Files are written by the native `SafExport` on its own
/// thread.
final class SafExportFolder implements ExportFolder {
  SafExportFolder({required SettingsRepo settings, MethodChannel? channel})
    : settings = NotesSettings(settings),
      _channel = channel ?? const MethodChannel('boooookkkss/saf');

  final NotesSettings settings;
  final MethodChannel _channel;

  @override
  Future<ExportTarget?> current() async {
    final uri = await settings.folder();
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
    await settings.setFolder(uri);
    return SafExportTarget(uri, channel: _channel);
  }
}

/// A folder inside a granted SAF tree: [uri] is the tree, [path] the folders below it ("Books"). The native side
/// resolves the path under the tree, creating folders where it is told to.
final class SafExportTarget implements ExportTarget {
  SafExportTarget(this.uri, {MethodChannel? channel, this.path = const []})
    : _channel = channel ?? const MethodChannel('boooookkkss/saf');

  final String uri;
  final List<String> path;
  final MethodChannel _channel;

  Map<String, Object?> _args([Map<String, Object?> extra = const {}]) => {
    'uri': uri,
    if (path.isNotEmpty) 'path': path,
    ...extra,
  };

  /// "primary:Documents/Vault" → "Documents/Vault".
  @override
  String get label {
    final i = uri.indexOf('/tree/');
    final root = () {
      if (i < 0) return uri;
      final id = Uri.decodeComponent(uri.substring(i + 6).split('/').first);
      final colon = id.indexOf(':');
      final p = colon < 0 ? id : id.substring(colon + 1);
      return p.isEmpty ? 'Storage' : p;
    }();
    return path.isEmpty ? root : '$root/${path.join('/')}';
  }

  @override
  Future<void> write(String fileName, String content) =>
      _channel.invokeMethod<void>(
        'writeFile',
        _args({'name': fileName, 'content': content}),
      );

  @override
  Future<ExportTarget> subfolder(String name) async {
    await _channel.invokeMethod<void>('mkdir', _args({'name': name}));
    return SafExportTarget(uri, channel: _channel, path: [...path, name]);
  }

  @override
  Future<List<String>> list() async =>
      (await _channel.invokeListMethod<String>('list', _args())) ?? const [];

  @override
  Future<String?> read(String name) =>
      _channel.invokeMethod<String>('readFile', _args({'name': name}));

  @override
  Future<void> delete(String name) =>
      _channel.invokeMethod<void>('deleteFile', _args({'name': name}));
}
