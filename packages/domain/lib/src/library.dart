// Phase 4 types: watched roots, shelves, library rows (docs/modules/domain.md "Phase 4 additions").
import 'engine_types.dart';
import 'reading.dart';

/// How a watched root's files are reached.
enum RootKind {
  /// A folder on disk (Windows; any plain path).
  folder,

  /// An Android Storage Access Framework tree; its files are mirrored into app storage and [WatchedRoot.path]
  /// is the mirror directory.
  saf,
}

/// A folder the user added to the library (device-local).
final class WatchedRoot {
  const WatchedRoot({
    required this.id,
    required this.kind,
    required this.path,
    required this.displayName,
    required this.addedAt,
    this.uri,
  });

  final String id;
  final RootKind kind;

  /// The directory the indexer walks.
  final String path;

  /// The SAF tree URI of a [RootKind.saf] root.
  final String? uri;
  final String displayName;
  final DateTime addedAt;

  @override
  bool operator ==(Object other) =>
      other is WatchedRoot &&
      other.id == id &&
      other.kind == kind &&
      other.path == path &&
      other.uri == uri &&
      other.displayName == displayName &&
      other.addedAt == addedAt;

  @override
  int get hashCode => Object.hash(id, kind, path, uri, displayName, addedAt);

  @override
  String toString() => 'WatchedRoot($id, ${kind.name}, $path)';
}

/// Whether this device holds a book's file.
enum BookPresence { local, cloud, downloading }

/// A shelf: one folder of one root that holds books. [shelfPath] is relative to the root with `/`; `''` is the
/// root itself (named [rootName]). Equality ignores [rootName].
final class ShelfKey {
  const ShelfKey({
    required this.rootId,
    required this.shelfPath,
    required this.rootName,
  });

  final String rootId;
  final String shelfPath;
  final String rootName;

  @override
  bool operator ==(Object other) =>
      other is ShelfKey &&
      other.rootId == rootId &&
      other.shelfPath == shelfPath;

  @override
  int get hashCode => Object.hash(rootId, shelfPath);

  /// The name segments from the root's folder down: `[rootName]` for the root shelf, else the path's folders.
  List<String> get segments =>
      shelfPath.isEmpty ? [rootName] : shelfPath.split('/');

  @override
  String toString() => 'ShelfKey($rootId, "$shelfPath")';
}

/// A shelf and how many books it holds.
final class ShelfCount {
  const ShelfCount(this.shelf, this.count);

  final ShelfKey shelf;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is ShelfCount && other.shelf == shelf && other.count == count;

  @override
  int get hashCode => Object.hash(shelf, count);
}

/// The title of each shelf: the folder's own name; where several shelves share it, the parent path joined with
/// `' / '` ("Fiction / Classics"), adding ancestors until the titles differ. A shelf with nothing left to add
/// ([ShelfKey.segments] used up) and still colliding (the same relative path under two roots) gets its root's
/// name in front; if even that is not unique, ` (2)`, ` (3)`… in root-id order.
Map<ShelfKey, String> shelfTitles(Iterable<ShelfKey> shelves) {
  final keys = shelves.toSet().toList();
  final depth = {for (final k in keys) k: 1};
  String title(ShelfKey k, [bool withRoot = false]) {
    final seg = k.segments;
    final d = depth[k]!.clamp(1, seg.length);
    final tail = seg.sublist(seg.length - d).join(' / ');
    return withRoot ? '${k.rootName} / $tail' : tail;
  }

  while (true) {
    final byTitle = <String, List<ShelfKey>>{};
    for (final k in keys) {
      byTitle.putIfAbsent(title(k).toLowerCase(), () => []).add(k);
    }
    var grew = false;
    for (final group in byTitle.values) {
      if (group.length < 2) continue;
      for (final k in group) {
        if (depth[k]! < k.segments.length) {
          depth[k] = depth[k]! + 1;
          grew = true;
        }
      }
    }
    if (!grew) break;
  }

  final result = <ShelfKey, String>{};
  final groups = <String, List<ShelfKey>>{};
  for (final k in keys) {
    groups.putIfAbsent(title(k).toLowerCase(), () => []).add(k);
  }
  final used = <String>{};
  for (final group in groups.values) {
    if (group.length == 1) {
      result[group.single] = title(group.single);
      used.add(title(group.single).toLowerCase());
    }
  }
  for (final group in groups.values) {
    if (group.length < 2) continue;
    group.sort((a, b) => a.rootId.compareTo(b.rootId));
    for (final k in group) {
      var t = title(k, true);
      if (used.contains(t.toLowerCase())) {
        var n = 2;
        while (used.contains('$t ($n)'.toLowerCase())) {
          n++;
        }
        t = '$t ($n)';
      }
      used.add(t.toLowerCase());
      result[k] = t;
    }
  }
  return result;
}

/// Orders shelf titles case-insensitively, then by case, so the order is total.
int compareShelfTitles(String a, String b) {
  final c = a.toLowerCase().compareTo(b.toLowerCase());
  return c != 0 ? c : a.compareTo(b);
}

/// A curated group of books (DESIGN §4.2).
final class Collection {
  const Collection({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Collection && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// A free label on a book.
final class Tag {
  const Tag({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is Tag && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// A book as the library shows it.
final class LibraryEntry {
  const LibraryEntry({
    required this.book,
    required this.presence,
    this.percent,
    this.lastReadAt,
    this.rootId,
    this.tagIds = const {},
    this.collectionIds = const {},
  });

  final Book book;
  final BookPresence presence;

  /// 0..1, null when the book was never opened.
  final double? percent;
  final DateTime? lastReadAt;

  /// The watched root the file came from; null for a book opened with the file picker.
  final String? rootId;
  final Set<String> tagIds;
  final Set<String> collectionIds;

  /// True when it has been started and not finished.
  bool get inProgress => percent != null && percent! > 0 && percent! < 1;
}

/// A `book_files` row, for the indexer's diff.
final class IndexedFile {
  const IndexedFile({
    required this.bookId,
    required this.partialHash,
    required this.localPath,
    required this.sizeBytes,
    required this.mtimeMs,
    required this.presence,
    required this.hasCover,
  });

  final String bookId;
  final String partialHash;
  final String localPath;
  final int sizeBytes;
  final int? mtimeMs;
  final BookPresence presence;

  /// The book row has a cover file name.
  final bool hasCover;
}

/// What the indexer learned about one file.
final class IndexedBook {
  const IndexedBook({
    required this.partialHash,
    required this.format,
    required this.localPath,
    required this.sizeBytes,
    required this.mtimeMs,
    required this.rootId,
    required this.shelfPath,
    this.title,
    this.author,
    this.coverPath,
    this.dominantColor,
    this.hasTextLayer = true,
  });

  final String partialHash;
  final BookFormat format;
  final String localPath;
  final int sizeBytes;
  final int mtimeMs;
  final String rootId;
  final String shelfPath;
  final String? title;
  final String? author;

  /// File name inside the covers directory, or null.
  final String? coverPath;

  /// ARGB, or null.
  final int? dominantColor;
  final bool hasTextLayer;
}
