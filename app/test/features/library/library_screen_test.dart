import 'dart:async';

import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/exporter.dart';
import 'package:boooookkkss/features/detail/book_detail_screen.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/main.dart' show BoooookkkssApp;
import 'package:boooookkkss/features/library/library_screen.dart';
import 'package:data/data.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'library_harness.dart';

final class _Actions extends LibraryActions {
  _Actions(super.ref, this.log);

  final List<String> log;

  @override
  Future<WatchedRoot?> addFolder() async {
    log.add('add');
    return null;
  }

  @override
  Future<void> rescanAll() async => log.add('rescan');
}

void main() {
  setUpAll(loadDesignSystemFonts);

  final fiction = shelf('Fiction/Classics', 3, title: 'Fiction / Classics');
  final poetry = shelf('Poetry/Classics', 1, title: 'Poetry / Classics');
  final science = shelf('Science', 2);
  final entries = [
    entry(
      '1',
      'Emma',
      shelf: 'Fiction/Classics',
      percent: 0.43,
      lastReadAt: DateTime.utc(2026, 3),
      author: 'Jane Austen',
    ),
    entry('2', 'Dune', shelf: 'Fiction/Classics'),
    entry(
      '3',
      'Persuasion',
      shelf: 'Fiction/Classics',
      percent: 0.1,
      lastReadAt: DateTime.utc(2026, 1),
    ),
    entry('4', 'Odes', shelf: 'Poetry/Classics'),
    entry('5', 'Cosmos', shelf: 'Science'),
    entry('6', 'Brief History', shelf: 'Science', presence: BookPresence.cloud),
  ];
  final shelves = [fiction, poetry, science];

  ImageProvider? lastCover;

  Future<List<Override>> overrides({
    List<LibraryEntry>? list,
    List<ShelfView>? shelfList,
    List<Override> extra = const [],
    WidgetTester? tester,
  }) async {
    final cover = await tester!.runAsync(
      () => coverPicture(const Color(0xFF1F7A70), const Color(0xFF0B1F1D)),
    );
    lastCover = cover;
    return libraryOverrides(
      entries: list ?? entries,
      shelves: shelfList ?? shelves,
      cover: cover,
      extra: extra,
    );
  }

  testWidgets('Currently Reading first, then the shelves; ribbon and %', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      size: const Size(412, 2400),
      overrides: await overrides(tester: tester),
      cover: lastCover,
    );
    double y(String id) =>
        tester.getTopLeft(find.byKey(LibraryScreen.sectionKey(id))).dy;
    expect(y('reading'), lessThan(y(fiction.id)));
    expect(y(fiction.id), lessThan(y(poetry.id)));
    expect(y(poetry.id), lessThan(y(science.id)));
    expect(find.text('CURRENTLY READING'), findsOneWidget);
    expect(find.text('FICTION / CLASSICS'), findsOneWidget);
    expect(find.text('POETRY / CLASSICS'), findsOneWidget);
    expect(
      find.text('43%'),
      findsNWidgets(2),
    ); // in Currently Reading and in its shelf
    expect(
      find.byType(Ribbon),
      findsNWidgets(4),
    ); // two books, each in two sections
    expect(find.byKey(LibraryScreen.coverKey('2')), findsOneWidget);
  });

  testWidgets('phone grid golden', (tester) async {
    await pumpLibrary(
      tester,
      size: phoneSize,
      overrides: await overrides(tester: tester),
      cover: lastCover,
    );
    await expectLater(
      find.byType(BoooookkkssApp),
      matchesGoldenFile('goldens/library_phone.png'),
    );
  });

  testWidgets('desktop: a wider grid and the shelves in the sidebar', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      size: desktopSize,
      platform: TargetPlatform.windows,
      overrides: await overrides(tester: tester),
      cover: lastCover,
    );
    expect(find.text('Fiction / Classics'), findsOneWidget); // sidebar row
    expect(find.text('Poetry / Classics'), findsOneWidget);
    expect(find.text('Science'), findsWidgets);
    expect(find.text('LIBRARY'), findsOneWidget);
    // Wide enough for the three Fiction books to share one row.
    final dune = tester.getTopLeft(find.byKey(LibraryScreen.coverKey('2')));
    final persuasion = tester.getTopLeft(
      find.byKey(LibraryScreen.coverKey('3')).last,
    );
    expect(persuasion.dy, dune.dy);
    expect(persuasion.dx, greaterThan(dune.dx));
    await expectLater(
      find.byType(BoooookkkssApp),
      matchesGoldenFile('goldens/library_desktop.png'),
    );
  });

  testWidgets('a sidebar shelf filters the library; the chip clears it', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      size: desktopSize,
      platform: TargetPlatform.windows,
      overrides: await overrides(tester: tester),
      cover: lastCover,
    );
    await tester.tap(find.text('Science').first);
    await tester.pumpAndSettle();
    expect(find.text('SCIENCE'), findsOneWidget);
    expect(find.text('FICTION / CLASSICS'), findsNothing);
    expect(find.text('CURRENTLY READING'), findsNothing);
    await tester.tap(find.byKey(LibraryScreen.clearFilterKey));
    await tester.pumpAndSettle();
    expect(find.text('FICTION / CLASSICS'), findsOneWidget);
    // Tapping the active shelf again also clears.
    await tester.tap(find.text('Science').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Science').first);
    await tester.pumpAndSettle();
    expect(find.text('FICTION / CLASSICS'), findsOneWidget);
  });

  testWidgets(
    'a cloud-only book is dimmed; its detail says it is not on this device',
    (tester) async {
      await pumpLibrary(
        tester,
        size: phoneSize,
        overrides: await overrides(tester: tester),
        cover: lastCover,
      );
      await tester.scrollUntilVisible(
        find.byKey(LibraryScreen.coverKey('6')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      // Clear of the pill and the bottom bar.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.cloud_outlined), findsOneWidget);
      await tester.tap(find.byKey(LibraryScreen.coverKey('6')));
      await tester.pumpAndSettle();
      // The detail screen says why there is no Continue.
      expect(find.byKey(BookDetailScreen.notOnDeviceKey), findsOneWidget);
    },
  );

  testWidgets('an empty library offers Add books', (tester) async {
    final log = <String>[];
    await pumpLibrary(
      tester,
      size: phoneSize,
      overrides: await overrides(
        tester: tester,
        list: const [],
        shelfList: const [],
        extra: [
          libraryActionsProvider.overrideWith((ref) => _Actions(ref, log)),
        ],
      ),
    );
    expect(find.text('NO BOOKS YET'), findsOneWidget);
    await expectLater(
      find.byType(BoooookkkssApp),
      matchesGoldenFile('goldens/library_empty.png'),
    );
    await tester.tap(find.byKey(LibraryScreen.addBooksKey));
    await tester.pump();
    expect(log, ['add']);
  });

  testWidgets('the + and … menus act', (tester) async {
    final log = <String>[];
    await pumpLibrary(
      tester,
      size: phoneSize,
      overrides: await overrides(
        tester: tester,
        extra: [
          libraryActionsProvider.overrideWith((ref) => _Actions(ref, log)),
        ],
      ),
    );
    await tester.tap(find.byKey(LibraryScreen.addFolderKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add folder'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryScreen.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rescan library'));
    await tester.pumpAndSettle();
    expect(log, ['add', 'rescan']);
  });

  testWidgets('More › Export notes… writes every annotated book', (
    tester,
  ) async {
    final db = AppDatabase.inMemory();
    addTearDown(() async {
      // Drift tidies its stream queries with timers in the test's zone: pump while it closes.
      var closed = false;
      unawaited(db.close().whenComplete(() => closed = true));
      for (var i = 0; i < 50 && !closed; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    });
    final book = (await tester.runAsync(
      () => db.books.ensureOpened(
        partialHash: 'x',
        format: BookFormat.epub,
        localPath: 'C:/x.epub',
        sizeBytes: 1,
        title: 'Emma',
      ),
    ))!;
    await tester.runAsync(
      () => db.annotations.add(
        bookId: book.id,
        kind: AnnotationKind.highlight,
        range: TextRange(
          start: Anchor(bookId: book.id, chapter: 0, offset: 0),
          end: Anchor(bookId: book.id, chapter: 0, offset: 3),
          quote: 'abc',
        ),
      ),
    );
    final target = _MemoryTarget();
    await pumpLibrary(
      tester,
      size: phoneSize,
      overrides: await overrides(
        tester: tester,
        extra: [
          exportFolderProvider.overrideWith((ref) async => _Folder(target)),
          annotationExporterProvider.overrideWith(
            (ref) async => AnnotationExporter(
              db: db,
              outline: (_) async =>
                  (outline: const <OutlineItem>[], fixedLayout: false),
            ),
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(LibraryScreen.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export notes…'));
    for (var i = 0; i < 20 && target.files.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    await tester.pump();
    expect(target.files.keys, ['Emma.md']);
    expect(target.files['Emma.md'], contains('> abc'));
    expect(find.text('Exported 1 book to memory'), findsOneWidget);
  });

  testWidgets('the scan status shows under the top bar', (tester) async {
    await pumpLibrary(
      tester,
      size: phoneSize,
      overrides: [
        ...libraryOverrides(
          entries: entries,
          shelves: shelves,
          status: 'Indexing 12 / 80',
        ),
      ],
    );
    expect(find.text('Indexing 12 / 80'), findsOneWidget);
  });

  testWidgets('books with no cover show the title tile', (tester) async {
    await pumpLibrary(
      tester,
      size: phoneSize,
      overrides: libraryOverrides(
        entries: [
          entry('9', 'No Cover Book', shelf: 'Science', coverPath: null),
        ],
        shelves: [science],
      ),
    );
    expect(find.text('NO COVER BOOK'), findsOneWidget);
  });

  testWidgets('holding a cover lifts it; scrolling over it does not', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      size: phoneSize,
      overrides: await overrides(tester: tester),
      cover: lastCover,
    );
    bool lifted(String id) => tester
        .widget<CoverCard>(
          find.descendant(
            of: find.byKey(LibraryScreen.coverKey(id)).first,
            matching: find.byType(CoverCard),
          ),
        )
        .lifted;
    final c = tester.getCenter(find.byKey(LibraryScreen.coverKey('2')));
    final hold = await tester.startGesture(c);
    await tester.pump(const Duration(milliseconds: 1400));
    expect(lifted('2'), isTrue);
    await hold.up();
    await tester.pumpAndSettle();
    expect(lifted('2'), isFalse);

    final scroll = await tester.startGesture(c);
    await tester.pump(const Duration(milliseconds: 600));
    await scroll.moveBy(const Offset(0, -120));
    await tester.pump(const Duration(milliseconds: 1400));
    expect(lifted('2'), isFalse);
    await scroll.up();
    await tester.pumpAndSettle();
  });
}

final class _MemoryTarget implements ExportTarget {
  final files = <String, String>{};

  @override
  String get label => 'memory';

  @override
  Future<void> write(String fileName, String content) async =>
      files[fileName] = content;
}

final class _Folder implements ExportFolder {
  _Folder(this.target);

  final ExportTarget target;

  @override
  Future<ExportTarget?> current() async => target;

  @override
  Future<ExportTarget?> pick() async => target;
}
