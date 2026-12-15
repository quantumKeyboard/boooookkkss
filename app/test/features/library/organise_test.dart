import 'dart:async';

import 'package:boooookkkss/features/detail/book_detail_screen.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/library/library_screen.dart';
import 'package:boooookkkss/features/library/organise.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'library_harness.dart';

/// Collections, tags and their links in memory, with the streams the providers watch.
final class FakeOrganise implements OrganiseActions {
  FakeOrganise(this.base);

  final List<LibraryEntry> base;
  final collections = <Collection>[];
  final tags = <Tag>[];
  final inCollection = <String, Set<String>>{};
  final tagged = <String, Set<String>>{};
  var _n = 0;
  final _entries = StreamController<List<LibraryEntry>>.broadcast();
  final _collections = StreamController<List<Collection>>.broadcast();
  final _tags = StreamController<List<Tag>>.broadcast();

  List<LibraryEntry> get entries => [
    for (final e in base)
      LibraryEntry(
        book: e.book,
        presence: e.presence,
        percent: e.percent,
        lastReadAt: e.lastReadAt,
        rootId: e.rootId,
        collectionIds: {
          for (final c in collections)
            if (inCollection[c.id]?.contains(e.book.id) ?? false) c.id,
        },
        tagIds: {
          for (final t in tags)
            if (tagged[t.id]?.contains(e.book.id) ?? false) t.id,
        },
      ),
  ];

  void _push() {
    _entries.add(entries);
    _collections.add(List.of(collections));
    _tags.add(List.of(tags));
  }

  Stream<List<LibraryEntry>> watchEntries() async* {
    yield entries;
    yield* _entries.stream;
  }

  Stream<List<Collection>> watchCollections() async* {
    yield List.of(collections);
    yield* _collections.stream;
  }

  Stream<List<Tag>> watchTags() async* {
    yield List.of(tags);
    yield* _tags.stream;
  }

  List<Override> get overrides => [
    libraryEntriesProvider.overrideWith((ref) => watchEntries()),
    collectionsProvider.overrideWith((ref) => watchCollections()),
    tagsProvider.overrideWith((ref) => watchTags()),
    organiseActionsProvider.overrideWithValue(this),
  ];

  @override
  Future<Collection> createCollection(String name) async {
    final c = Collection(id: 'c${_n++}', name: name);
    collections.add(c);
    _push();
    return c;
  }

  @override
  Future<void> renameCollection(String id, String name) async {
    final i = collections.indexWhere((c) => c.id == id);
    collections[i] = Collection(id: id, name: name);
    _push();
  }

  @override
  Future<void> deleteCollection(String id) async {
    collections.removeWhere((c) => c.id == id);
    inCollection.remove(id);
    _push();
  }

  @override
  Future<void> addToCollection(String collectionId, String bookId) async {
    inCollection.putIfAbsent(collectionId, () => {}).add(bookId);
    _push();
  }

  @override
  Future<void> deleteTag(String id) async {
    tags.removeWhere((t) => t.id == id);
    tagged.remove(id);
    _push();
  }

  @override
  Future<void> removeFromCollection(String collectionId, String bookId) async {
    inCollection[collectionId]?.remove(bookId);
    _push();
  }

  @override
  Future<Tag> createTag(String name) async {
    final t = Tag(id: 't${_n++}', name: name);
    tags.add(t);
    _push();
    return t;
  }

  @override
  Future<void> attachTag(String tagId, String bookId) async {
    tagged.putIfAbsent(tagId, () => {}).add(bookId);
    _push();
  }

  @override
  Future<void> detachTag(String tagId, String bookId) async {
    tagged[tagId]?.remove(bookId);
    _push();
  }
}

void main() {
  setUpAll(loadDesignSystemFonts);

  final shelves = [shelf('Fiction', 3)];
  List<LibraryEntry> books() => [
    entry('a', 'Alpha', shelf: 'Fiction'),
    entry('b', 'Bravo', shelf: 'Fiction'),
    entry('c', 'Charlie', shelf: 'Fiction'),
  ];

  Future<FakeOrganise> pump(
    WidgetTester tester, {
    String location = '/library',
    Size size = const Size(1440, 900),
    TargetPlatform platform = TargetPlatform.windows,
  }) async {
    final fake = FakeOrganise(books());
    await pumpLibrary(
      tester,
      size: size,
      platform: platform,
      location: location,
      overrides: libraryOverrides(
        shelves: shelves,
        entriesStream: false,
        extra: fake.overrides,
      ),
    );
    return fake;
  }

  Future<void> rightClick(WidgetTester tester, String id) async {
    final g = await tester.startGesture(
      tester.getCenter(find.byKey(LibraryScreen.coverKey(id)).first),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await g.up();
    await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, Key field, String text) async {
    final input = find.descendant(
      of: find.byKey(field),
      matching: find.byType(EditableText),
    );
    await tester.enterText(input, text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> closeSheet(WidgetTester tester) async {
    // The scrim: well above the sheet (the very top edge belongs to the shell).
    await tester.tapAt(Offset(tester.view.physicalSize.width / 2, 300));
    await tester.pumpAndSettle();
  }

  bool shown(String id) =>
      find.byKey(LibraryScreen.coverKey(id)).evaluate().isNotEmpty;

  testWidgets('create a collection, add two books, remove one, filter', (
    tester,
  ) async {
    final fake = await pump(tester);
    expect(find.byKey(LibraryScreen.collectionChipKey('c0')), findsNothing);

    // Alpha: create "Reads" from its menu; it is added to it.
    await rightClick(tester, 'a');
    await submit(tester, OrganiseKeys.newCollection, 'Reads');
    expect(fake.inCollection['c0'], {'a'});
    // Bravo: toggle the existing collection on.
    await closeSheet(tester);
    await rightClick(tester, 'b');
    await tester.tap(find.byKey(OrganiseKeys.collection('c0')));
    await tester.pumpAndSettle();
    expect(fake.inCollection['c0'], {'a', 'b'});
    await closeSheet(tester);

    // The chip filters every section.
    await tester.tap(find.byKey(LibraryScreen.collectionChipKey('c0')));
    await tester.pumpAndSettle();
    expect([shown('a'), shown('b'), shown('c')], [true, true, false]);

    // Remove Bravo from it.
    await rightClick(tester, 'b');
    await tester.tap(find.byKey(OrganiseKeys.collection('c0')));
    await tester.pumpAndSettle();
    await closeSheet(tester);
    expect(fake.inCollection['c0'], {'a'});
    expect([shown('a'), shown('b'), shown('c')], [true, false, false]);

    // Tapping the chosen chip clears the filter.
    await tester.tap(find.byKey(LibraryScreen.collectionChipKey('c0')));
    await tester.pumpAndSettle();
    expect([shown('a'), shown('b'), shown('c')], [true, true, true]);
  });

  testWidgets('tag a book and filter by tag; a collection replaces a tag', (
    tester,
  ) async {
    final fake = await pump(tester);
    await rightClick(tester, 'c');
    await submit(tester, OrganiseKeys.newTag, 'to-read');
    expect(fake.tagged['t0'], {'c'});
    await tester.tap(find.byKey(OrganiseKeys.tag('t0'))); // detach
    await tester.pumpAndSettle();
    expect(fake.tagged['t0'], isEmpty);
    await tester.tap(find.byKey(OrganiseKeys.tag('t0'))); // attach again
    await tester.pumpAndSettle();
    await closeSheet(tester);

    await tester.tap(find.byKey(LibraryScreen.tagChipKey('t0')));
    await tester.pumpAndSettle();
    expect([shown('a'), shown('b'), shown('c')], [false, false, true]);

    await rightClick(tester, 'c');
    await submit(tester, OrganiseKeys.newCollection, 'Shelf');
    await closeSheet(tester);
    await tester.tap(find.byKey(LibraryScreen.collectionChipKey('c1')));
    await tester.pumpAndSettle();
    // Only one filter at a time: the tag no longer applies, the collection does.
    expect([shown('a'), shown('b'), shown('c')], [false, false, true]);
    await tester.tap(find.byKey(LibraryScreen.collectionChipKey('c1')));
    await tester.pumpAndSettle();
    expect([shown('a'), shown('b'), shown('c')], [true, true, true]);
  });

  testWidgets('the detail … menu tags and collects the book', (tester) async {
    final fake = await pump(tester, location: bookDetailRoute('b'));
    await tester.tap(find.byKey(BookDetailScreen.menuKey));
    await tester.pumpAndSettle();
    await submit(tester, OrganiseKeys.newCollection, 'Favourites');
    await submit(tester, OrganiseKeys.newTag, 'classic');
    expect(fake.inCollection['c0'], {'b'});
    expect(fake.tagged['t1'], {'b'});
    expect(find.text('Favourites'), findsOneWidget);
  });

  testWidgets('a touch pull released in place opens the menu', (tester) async {
    await pump(
      tester,
      size: const Size(412, 915),
      platform: TargetPlatform.android,
    );
    final g = await tester.startGesture(
      tester.getCenter(find.byKey(LibraryScreen.coverKey('a')).first),
    );
    await tester.pump(const Duration(milliseconds: 1400));
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byKey(OrganiseKeys.newCollection), findsOneWidget);
  });

  testWidgets('collections: rename and delete; a deleted one vanishes', (
    tester,
  ) async {
    final fake = await pump(tester);
    await fake.createCollection('Old');
    await fake.createCollection('Keep');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryScreen.collectionChipKey('c0')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(LibraryScreen.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collections…'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(OrganiseKeys.manageRename('c0')));
    await tester.pumpAndSettle();
    await submit(tester, OrganiseKeys.manageField('c0'), 'Older');
    expect(fake.collections.first.name, 'Older');
    expect(find.text('Older'), findsWidgets);

    await submit(tester, OrganiseKeys.manageNew, 'Third');
    expect(fake.collections.map((c) => c.name), ['Older', 'Keep', 'Third']);

    // Deleting the collection that is the active filter also clears the filter.
    await tester.tap(find.byKey(OrganiseKeys.manageDelete('c0')));
    await tester.pumpAndSettle();
    // Written after the undo window (T729).
    expect(fake.collections, hasLength(3));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(fake.collections.map((c) => c.name), ['Keep', 'Third']);
    await closeSheet(tester);
    expect(find.byKey(LibraryScreen.collectionChipKey('c0')), findsNothing);
    expect([shown('a'), shown('b'), shown('c')], [true, true, true]);
  });
}
