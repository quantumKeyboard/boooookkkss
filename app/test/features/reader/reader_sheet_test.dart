import 'package:boooookkkss/features/reader/reader_sheet.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

double _opacity(WidgetTester tester, String key) =>
    tester.widget<AnimatedOpacity>(find.byKey(Key(key))).opacity;

Future<void> _openSheet(WidgetTester tester, ReaderHarness h) async {
  await tester.tapAt(const Offset(200, 150));
  await h.settle(tester, rounds: 2);
}

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets(
    'a centre tap shows the header and the sheet; A hides the sheet',
    (tester) async {
      final h = ReaderHarness(FakeBookDocument());
      await h.pump(tester, size: const Size(400, 800));
      expect(_opacity(tester, 'reader.sheet'), 0);
      await _openSheet(tester, h);
      expect(_opacity(tester, 'reader.sheet'), 1);
      expect(_opacity(tester, 'reader.chrome'), 1);
      await tester.tap(find.byKey(const Key('reader.settings')));
      await h.settle(tester, rounds: 2);
      expect(_opacity(tester, 'reader.sheet'), 0);
      expect(_opacity(tester, 'reader.chrome'), 1);
    },
  );

  testWidgets(
    'font, spacing, margins and theme relay out with new CSS and persist',
    (tester) async {
      final doc = FakeBookDocument();
      final h = ReaderHarness(doc)..closeDb = false;
      await h.pump(tester, size: const Size(400, 800));
      await _openSheet(tester, h);
      final before = doc.layouts.length;

      await tester.tap(find.byKey(const Key('sheet.font.lora')));
      await h.settle(tester, rounds: 4);
      expect(doc.layouts.length, before + 1);
      expect(doc.layouts.last.userCss, contains(ReaderFonts.lora.family));

      await tester.tap(find.byKey(const Key('sheet.lineHeight.1.9')));
      await h.settle(tester, rounds: 4);
      expect(doc.layouts.last.userCss, contains('1.9'));

      await tester.tap(find.byKey(const Key('sheet.margin.44')));
      await h.settle(tester, rounds: 4);
      expect(h.state!.prefs.marginPt, 44);

      await tester.tap(find.byKey(const Key('sheet.theme.sepia')));
      await h.settle(tester, rounds: 4);
      expect(h.state!.prefs.themeId, 'sepia');
      expect(h.state!.prefs.lightThemeId, 'sepia');
      await tester.tap(find.byKey(const Key('sheet.dayNight')));
      await h.settle(tester, rounds: 4);
      expect(h.state!.prefs.themeId, 'ink');
      final layouts = doc.layouts.length;

      await tester.tap(find.byKey(const Key('sheet.mode.Pages')));
      await h.settle(tester, rounds: 4);
      expect(h.state!.prefs.mode, ReadingMode.paged);
      expect(doc.layouts.length, layouts, reason: 'the mode does not relayout');

      final expected = h.state!.prefs;
      await h.close(tester);

      // The same book reopens with its prefs; a new book starts from the last used ones.
      final again = ReaderHarness(doc, db: h.db)..closeDb = false;
      await again.pump(tester, size: const Size(400, 800));
      expect(again.state!.prefs, expected);
      await again.close(tester);
      final other = ReaderHarness(
        FakeBookDocument(title: 'Other'),
        db: h.db,
        hash: 'h2',
      );
      await other.pump(tester, size: const Size(400, 800));
      expect(other.bookId, isNot(h.bookId));
      expect(other.state!.prefs, expected);
    },
  );

  testWidgets('the size slider relays out once, on release', (tester) async {
    final doc = FakeBookDocument();
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    await _openSheet(tester, h);
    final before = doc.layouts.length;
    final slider = find.byKey(const Key('sheet.size'));
    final gesture = await tester.startGesture(tester.getCenter(slider));
    for (var i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(12, 0));
      await tester.pump();
    }
    expect(doc.layouts.length, before);
    await gesture.up();
    await h.settle(tester, rounds: 4);
    expect(doc.layouts.length, before + 1);
    expect(h.state!.prefs.sizePt, greaterThan(20));
  });

  testWidgets('a PDF sheet offers fit instead of typography', (tester) async {
    final h = ReaderHarness(
      FakeBookDocument(format: BookFormat.pdf, pagesPerChapter: 1),
    );
    await h.pump(tester, size: const Size(400, 800));
    await _openSheet(tester, h);
    expect(find.byKey(const Key('sheet.fonts')), findsNothing);
    await tester.tap(find.byKey(const Key('sheet.fit.Fit page')));
    await h.settle(tester, rounds: 4);
    expect(h.state!.prefs.fit, FixedFit.page);
  });

  for (final theme in ['ink', 'paper']) {
    testWidgets('golden: reader sheet in $theme', (tester) async {
      tester.view
        ..physicalSize = const Size(412, 360)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prefs = ReaderPrefs.defaults.copyWith(themeId: theme);
      final t = ReaderThemes.byId(theme);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: t.background,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ReaderSheet(
                prefs: prefs,
                reflowable: true,
                onChanged: (_) {},
                actions: [
                  (label: 'Contents', key: const Key('a'), onTap: () {}),
                  (label: 'Search', key: const Key('b'), onTap: () {}),
                  (label: 'Go to', key: const Key('c'), onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle(); // the selected font scrolls into view
      await expectLater(
        find.byType(ReaderSheet),
        matchesGoldenFile('goldens/reader_sheet_$theme.png'),
      );
    });
  }
}
