// T515: annotations end to end on a real book, on Windows and on the emulator:
// select → highlight → note → reopen → change font size and margins → bookmark → the list jumps → export → auto-sync.
// Run: `flutter test integration_test/annotations_test.dart -d windows` (or `-d emulator-5554`).
import 'dart:io';

import 'package:boooookkkss/features/annotations/annotated_page.dart';
import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/selection.dart';
import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/main.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:domain/domain.dart' as d show Rect;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';

Offset mid(d.Rect r) => Offset((r.left + r.right) / 2, (r.top + r.bottom) / 2);

String squeeze(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('annotations end to end', (tester) async {
    relaxRootFfiBudget();
    final support = Directory.systemTemp.createTempSync('bk_ann_');
    final exportDir = Directory('${support.path}/export')..createSync();
    final bookPath = testBook(support, epub: true);
    report('ANN book: $bookPath');
    await tester.pumpWidget(
      BoooookkkssApp(
        overrides: [
          appSupportDirProvider.overrideWith((ref) async => support.path),
          pickBookFileProvider.overrideWithValue(() async => bookPath),
          // The SAF picker is checked by hand (T514); here both platforms export into a plain folder.
          exportFolderProvider.overrideWith((ref) async {
            final db = await ref.watch(appDatabaseProvider.future);
            return DesktopExportFolder(
              settings: db.settings,
              pickDirectory: () async => exportDir.path,
            );
          }),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Future<OpenReader> open() async {
      await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
      await pumpUntil(
        tester,
        () => find.byType(PageTiles).evaluate().isNotEmpty,
        what: 'the first page',
      );
      await settle(tester);
      return OpenReader(tester);
    }

    var reader = await open();
    final db = await reader.container.read(appDatabaseProvider.future);
    final bookId = reader.bookId;
    Future<List<Annotation>> stored() => db.annotations.watchBook(bookId).first;

    // A chapter with prose: the fourth outline entry.
    final outline = await reader.controller.outline();
    final chapterStart = outline[3.clamp(0, outline.length - 1)].target;
    reader.controller.goTo(chapterStart);
    await settle(tester);

    Future<int> pageOf(Anchor a) async =>
        (await reader.state.layout!.geometry.locate(a)).page;
    RegisteredPage registered(int page) => tester.state(
      find.byWidgetPredicate((w) => w is AnnotatedPage && w.page == page),
    ) as RegisteredPage;

    // ---- select → highlight (green)
    final page = await pageOf(chapterStart);
    final text = await reader.state.layout!.text.get(page);
    final viewport = reader.state.layout!.viewport;
    final letters = [
      for (var i = 0; i < text.glyphs.length; i++)
        if (text.glyphs[i].box.width > 0 &&
            RegExp('[A-Za-z]')
                .hasMatch(String.fromCharCode(text.glyphs[i].codeUnit)))
          i,
    ];
    final first = letters[letters.length ~/ 4];
    final last = letters.lastWhere(
      (i) =>
          i > first + 40 &&
          i < first + 120 &&
          mid(text.glyphs[i].box).dy < viewport.height * 0.6,
      orElse: () => letters[letters.length ~/ 4 + 40],
    );
    final from = registered(page).toGlobal(mid(text.glyphs[first].box));
    final to = registered(page).toGlobal(mid(text.glyphs[last].box));
    final touch = Platform.isAndroid;
    final gesture = await tester.startGesture(
      from,
      kind: touch ? PointerDeviceKind.touch : PointerDeviceKind.mouse,
    );
    if (touch) {
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 200));
    }
    for (var s = 1; s <= 10; s++) {
      await gesture.moveTo(Offset.lerp(from, to, s / 10)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await settle(tester, frames: 10);
    expect(find.byKey(const Key('selection.toolbar')), findsOneWidget);
    await tester.tap(find.byKey(const Key('toolbar.color.green')));
    await settle(tester, frames: 10);
    var all = await stored();
    expect(all, hasLength(1));
    final highlight = all.single;
    expect(highlight.kind, AnnotationKind.highlight);
    expect(highlight.color, HighlightColor.green);
    report(
      'ANN highlight: ${highlight.range.start.chapter}:'
      '${highlight.range.start.offset}..${highlight.range.end.offset} '
      '"${squeeze(highlight.range.quote!)}"',
    );

    // ---- tap it → note
    await tester.tapAt(
      registered(page).toGlobal(mid(text.glyphs[first + 2].box)),
    );
    await settle(tester, frames: 10);
    await tester.tap(find.byKey(const Key('toolbar.note')));
    await settle(tester, frames: 15);
    await tester.enterText(
      find.byKey(const Key('note.field')),
      'Integration note',
    );
    await tester.tap(find.byKey(const Key('note.save')));
    await settle(tester, frames: 15);
    all = await stored();
    expect(all.single.kind, AnnotationKind.note);
    expect(all.single.note, 'Integration note');

    // ---- reopen: still stored, still painted
    GoRouter.of(tester.element(find.byType(ReaderScreen))).go('/');
    await settle(tester);
    reader = await open();
    expect(await stored(), hasLength(1));
    reader.controller.goTo(highlight.range.start);
    await settle(tester);
    expect(
      find.byKey(ValueKey('ann-${await pageOf(highlight.range.start)}')),
      findsOneWidget,
    );

    // ---- relayout: the highlight's glyphs still spell its quote
    Future<String> paintedText(Annotation a) async {
      final layout = reader.state.layout!;
      final out = StringBuffer();
      for (var p = await pageOf(a.range.start); p < layout.pageCount; p++) {
        final t = await layout.text.get(p);
        var past = false;
        for (final g in t.glyphs) {
          if (a.covers(g.chapter, g.offset)) out.writeCharCode(g.codeUnit);
          if (g.chapter > a.range.end.chapter ||
              (g.chapter == a.range.end.chapter &&
                  g.offset >= a.range.end.offset)) {
            past = true;
          }
        }
        if (past) break;
      }
      return out.toString();
    }

    for (final (size, margin) in [(24.0, 40.0), (12.0, 8.0)]) {
      final before = reader.state.layout!.signature;
      await reader.controller.setPrefs(
        reader.state.prefs.copyWith(sizePt: size, marginPt: margin),
      );
      await pumpUntil(
        tester,
        () => reader.state.layout?.signature != before,
        what: 'the relayout',
      );
      reader.controller.goTo(highlight.range.start);
      await settle(tester);
      final now = (await stored()).single;
      expect(squeeze(await paintedText(now)), squeeze(highlight.range.quote!));
      final annKey = ValueKey('ann-${await pageOf(now.range.start)}');
      await pumpUntil(
        tester,
        () => find.byKey(annKey).evaluate().length == 1,
        what: 'the highlight drawn on its page',
      );
      expect(find.byKey(annKey), findsOneWidget);
      report(
        'ANN relayout ${size}pt/${margin}pt: quote intact on page '
        '${await pageOf(now.range.start)}',
      );
    }

    // ---- bookmark at a later chapter, then the list jumps back to each
    final later = outline[6.clamp(0, outline.length - 1)].target;
    reader.controller.goTo(later);
    await settle(tester);
    Future<void> openSheet() async {
      await tester.tapAt(tester.getCenter(find.byType(ReaderScreen)));
      await settle(tester, frames: 10);
    }

    await openSheet();
    await tester.tap(find.byKey(const Key('sheet.bookmark')));
    await settle(tester, frames: 10);
    final bookmark = (await stored()).firstWhere(
      (a) => a.kind == AnnotationKind.bookmark,
    );
    expect(find.text('Remove bookmark'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sheet.annotations')));
    await settle(tester, frames: 15);
    await pumpUntil(
      tester,
      () => find.byKey(Key('ann.row.${highlight.id}')).evaluate().isNotEmpty,
      what: 'the highlight row',
    );
    await tester.ensureVisible(find.byKey(Key('ann.row.${highlight.id}')));
    await settle(tester, frames: 5);
    await tester.tap(find.byKey(Key('ann.row.${highlight.id}')));
    await settle(tester);
    expect(reader.state.position, highlight.range.start);

    await openSheet();
    await tester.tap(find.byKey(const Key('sheet.annotations')));
    await pumpUntil(
      tester,
      () => find.byKey(Key('ann.row.${bookmark.id}')).evaluate().isNotEmpty,
      what: 'the bookmark row',
    );
    await tester.ensureVisible(find.byKey(Key('ann.row.${bookmark.id}')));
    await settle(tester, frames: 5);
    await tester.tap(find.byKey(Key('ann.row.${bookmark.id}')));
    await pumpUntil(
      tester,
      () => reader.state.position == bookmark.range.start,
      what: 'the reader at the bookmark',
    );
    expect(reader.state.position, bookmark.range.start);
    final markKey = ValueKey(
      'bookmark-mark-${await pageOf(bookmark.range.start)}',
    );
    await pumpUntil(
      tester,
      () => find.byKey(markKey).evaluate().length == 1,
      what: 'the bookmark mark on its page',
    );
    expect(find.byKey(markKey), findsOneWidget);

    // ---- export
    await openSheet();
    await tester.tap(find.byKey(const Key('sheet.annotations')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('export.run')).evaluate().isNotEmpty,
      what: 'the export row',
    );
    await tester.ensureVisible(find.byKey(const Key('export.run')));
    await settle(tester, frames: 5);
    await tester.tap(find.byKey(const Key('export.run')));
    File? exported;
    await pumpUntil(tester, () {
      // Since Phase 6 the books' notes go to <folder>/Books/.
      final books = Directory('${exportDir.path}/Books');
      if (!books.existsSync()) return false;
      final files = books.listSync().whereType<File>().where(
        (f) => f.path.endsWith('.md'),
      );
      exported = files.isEmpty ? null : files.single;
      return exported != null;
    }, what: 'the export');
    final md = exported!.readAsStringSync();
    expect(md, startsWith('---\ntitle: '));
    expect(md, contains('book_id: "$bookId"'));
    expect(md, contains('notes: 1'));
    expect(md, contains('bookmarks: 1'));
    expect(md, contains('Integration note'));
    expect(md, contains('### '));
    final words = squeeze(highlight.range.quote!).split(' ').take(3).join(' ');
    expect(md, contains(words));
    report('ANN export: ${exported!.path} (${md.length} chars)');

    // ---- auto-sync: on, then a change reaches the file within 5 s
    await tester.ensureVisible(find.byKey(const Key('export.autoSync')));
    await tester.tap(find.byKey(const Key('export.autoSync')));
    await settle(tester, frames: 20);
    expect(await db.settings.get('notes.autoSync'), 'true');
    final watch = Stopwatch()..start();
    await db.annotations.update(
      (await stored())
          .firstWhere((a) => a.id == highlight.id)
          .copyWith(note: 'Changed by auto-sync'),
    );
    await pumpUntil(
      tester,
      () {
        // The app may hold the file while it rewrites it (Windows sharing violation): try again next frame.
        try {
          return exported!.readAsStringSync().contains('Changed by auto-sync');
        } on FileSystemException {
          return false;
        }
      },
      what: 'auto-sync',
      timeout: const Duration(seconds: 5),
    );
    report('ANN auto-sync: change → file in ${watch.elapsedMilliseconds} ms');
  });
}
