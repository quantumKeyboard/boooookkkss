import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:file_selector/file_selector.dart';

/// The platform part of "Add folder" (docs/modules/library.md); tests substitute a fake.
abstract interface class FolderSource {
  /// Asks the user for a folder and records it as a watched root (the existing root when it is already
  /// watched). Null when cancelled.
  Future<WatchedRoot?> pick();

  /// Brings the files of [root] to where the indexer looks. Android mirrors the SAF tree into app storage;
  /// desktop folders are scanned in place, so it does nothing there.
  Future<void> sync(WatchedRoot root);

  /// Forgets [root]: drops its grant and mirror on Android, then its library rows.
  Future<void> release(WatchedRoot root);
}

/// A folder on disk, scanned in place (Windows, and any plain path).
final class DesktopFolderSource implements FolderSource {
  DesktopFolderSource({
    required this.library,
    Future<String?> Function()? pickDirectory,
  }) : _pick = pickDirectory ?? getDirectoryPath;

  final LibraryRepo library;
  final Future<String?> Function() _pick;

  @override
  Future<WatchedRoot?> pick() async {
    final path = await _pick();
    if (path == null || path.isEmpty) return null;
    final normal = path.replaceAll('\\', '/').replaceFirst(RegExp(r'/+$'), '');
    for (final root in await library.roots()) {
      if (root.kind == RootKind.folder &&
          root.path.replaceAll('\\', '/').replaceFirst(RegExp(r'/+$'), '') ==
              normal) {
        return root;
      }
    }
    final name = normal.substring(normal.lastIndexOf('/') + 1);
    return library.addRoot(
      kind: RootKind.folder,
      path: path,
      displayName: name.isEmpty ? path : name,
    );
  }

  @override
  Future<void> sync(WatchedRoot root) async {}

  @override
  Future<void> release(WatchedRoot root) => library.removeRoot(root.id);
}
