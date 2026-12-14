import 'dart:io';
import 'dart:isolate';

import 'models.dart';

/// The file extensions the library indexes (lower case, with the dot). No TXT (ADR 0011).
const supportedBookExtensions = {
  '.epub',
  '.pdf',
  '.mobi',
  '.fb2',
  '.xps',
  '.cbz',
};

/// Whether [path] names a file the library indexes.
bool isSupportedBookFile(String path) {
  final slash = path.lastIndexOf(RegExp(r'[/\\]'));
  final dot = path.lastIndexOf('.');
  if (dot <= slash + 1) return false;
  return supportedBookExtensions.contains(path.substring(dot).toLowerCase());
}

/// Walks [rootPath] on a background isolate and returns every supported file with its shelf path.
/// Folders whose name starts with `.` or `$` and links to folders are not entered; unreadable folders
/// and files are reported, not thrown.
Future<FolderScan> scanFolder(String rootPath) =>
    Isolate.run(() => scanFolderSync(rootPath));

/// [scanFolder] on the calling isolate (blocking IO: tests and isolates only).
FolderScan scanFolderSync(String rootPath) {
  final files = <FoundFile>[];
  final errors = <ScanError>[];
  final root = rootPath.replaceAll('\\', '/').replaceFirst(RegExp(r'/+$'), '');

  void walk(Directory dir) {
    final List<FileSystemEntity> entries;
    try {
      entries = dir.listSync(followLinks: false);
    } on FileSystemException catch (e) {
      errors.add(ScanError(dir.path, e.message));
      return;
    }
    for (final entry in entries) {
      final path = entry.path;
      final name = path.substring(path.lastIndexOf(RegExp(r'[/\\]')) + 1);
      try {
        if (entry is Directory) {
          if (name.startsWith('.') || name.startsWith(r'$')) continue;
          walk(entry);
        } else if (entry is File) {
          if (!isSupportedBookFile(path)) continue;
          final stat = entry.statSync();
          if (stat.type != FileSystemEntityType.file) continue;
          final folder = path.replaceAll('\\', '/');
          final dirPart = folder.substring(0, folder.lastIndexOf('/'));
          var rel = dirPart.length > root.length
              ? dirPart.substring(root.length)
              : '';
          rel = rel.replaceAll(RegExp(r'^/+'), '');
          files.add(
            FoundFile(
              path: path,
              shelfPath: rel,
              sizeBytes: stat.size,
              mtimeMs: stat.modified.toUtc().millisecondsSinceEpoch,
            ),
          );
        }
        // Links are skipped: a link to a folder could loop, a link to a file is a second copy.
      } on FileSystemException catch (e) {
        errors.add(ScanError(path, e.message));
      }
    }
  }

  final rootDir = Directory(rootPath);
  if (!rootDir.existsSync()) {
    errors.add(ScanError(rootPath, 'folder not found'));
  } else {
    walk(rootDir);
  }
  files.sort((a, b) => a.path.compareTo(b.path));
  return FolderScan(files, errors);
}
