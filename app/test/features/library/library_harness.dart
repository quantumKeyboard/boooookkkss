import 'dart:ui' as ui;

import 'package:boooookkkss/features/library/library_cover.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/main.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_overrides.dart';

LibraryEntry entry(
  String id,
  String title, {
  double? percent,
  String shelf = '',
  String? rootId = 'r',
  BookPresence presence = BookPresence.local,
  DateTime? lastReadAt,
  String? author,
  String? coverPath = 'c.jpg',
  int? dominantColor,
  Set<String> tagIds = const {},
  Set<String> collectionIds = const {},
}) => LibraryEntry(
  book: Book(
    id: id,
    partialHash: 'h$id',
    format: BookFormat.epub,
    addedAt: DateTime.utc(2026),
    title: title,
    author: author,
    shelfPath: rootId == null ? null : shelf,
    coverPath: coverPath,
    dominantColor: dominantColor,
  ),
  presence: presence,
  percent: percent,
  lastReadAt: lastReadAt,
  rootId: rootId,
  tagIds: tagIds,
  collectionIds: collectionIds,
);

ShelfView shelf(String path, int count, {String root = 'r', String? title}) =>
    ShelfView(
      ShelfKey(rootId: root, shelfPath: path, rootName: 'Books'),
      title ?? (path.isEmpty ? 'Books' : path.split('/').last),
      count,
    );

/// A 2:3 picture with a vertical gradient from [top] to [bottom].
Future<MemoryImage> coverPicture(Color top, Color bottom) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 200, 300),
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, 300), [
        top,
        bottom,
      ]),
  );
  final image = await rec.endRecording().toImage(200, 300);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return MemoryImage(bytes!.buffer.asUint8List());
}

List<Override> libraryOverrides({
  List<LibraryEntry> entries = const [],
  List<ShelfView> shelves = const [],
  String? status,
  ImageProvider? cover,
  List<Override> extra = const [],

  /// False when [extra] supplies the entries, collections and tags streams itself.
  bool entriesStream = true,

  /// The saved words of every book.
  List<VocabCard> bookVocab = const [],
}) => [
  ...appTestOverrides(stubLibrary: false, bookVocab: bookVocab),
  if (entriesStream) ...[
    libraryEntriesProvider.overrideWith((ref) => Stream.value(entries)),
    collectionsProvider.overrideWith((ref) => Stream.value(const [])),
    tagsProvider.overrideWith((ref) => Stream.value(const [])),
  ],
  shelvesProvider.overrideWithValue(shelves),
  scanStatusProvider.overrideWith((ref) => Stream.value(status)),
  watchedRootsProvider.overrideWith((ref) => Stream.value(const [])),
  coverImageProvider.overrideWith((ref, path) => path == null ? null : cover),
  ...extra,
];

Future<void> pumpLibrary(
  WidgetTester tester, {
  required Size size,
  required List<Override> overrides,
  TargetPlatform platform = TargetPlatform.android,
  ImageProvider? cover,
  String location = '/library',
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  debugDefaultTargetPlatformOverride = platform;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  await tester.pumpWidget(
    BoooookkkssApp(initialLocation: location, overrides: overrides),
  );
  await tester.runAsync(() async {
    final context = tester.element(find.byType(BoooookkkssApp));
    if (cover != null) await precacheImage(cover, context);
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pumpAndSettle();
}

const phoneSize = Size(412, 915);
const desktopSize = Size(1440, 900);
