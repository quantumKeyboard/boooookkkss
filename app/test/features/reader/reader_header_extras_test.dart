import 'package:boooookkkss/features/reader/reader_header.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/stats/stats_format.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

double _chrome(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(const Key('reader.chrome')))
    .opacity;

void main() {
  setUpAll(loadDesignSystemFonts);

  test('readerProgressCaption', () {
    expect(readerProgressCaption(null, null), isNull);
    expect(readerProgressCaption(0.341, null), '34 %');
    expect(
      readerProgressCaption(0.341, const Duration(hours: 2, minutes: 10)),
      '34 % · 2 h 10 min left',
    );
    expect(
      readerProgressCaption(0.99, const Duration(seconds: 20)),
      '99 % · Less than a minute left',
    );
    expect(
      readerProgressCaption(0, const Duration(minutes: 45)),
      '0 % · 45 min left',
    );
  });

  testWidgets('the header shows progress and time left', (tester) async {
    final h = ReaderHarness(FakeBookDocument(title: 'Emma'));
    await h.pump(
      tester,
      size: const Size(400, 800),
      captions: true,
      overrides: [
        bookProgressProvider.overrideWith(
          (ref, id) => Stream.value(
            BookProgress(
              anchor: Anchor(bookId: id, chapter: 0, offset: 0),
              percent: 0.34,
              updatedAt: DateTime(2026),
            ),
          ),
        ),
        bookRemainingProvider.overrideWith(
          (ref, id) =>
              (time: const Duration(hours: 2, minutes: 10), sessions: 3),
        ),
      ],
    );
    h.controller.toggleChrome();
    await h.settle(tester, rounds: 3);
    expect(
      tester.widget<Text>(find.byKey(const Key('reader.caption'))).data,
      '34 % · 2 h 10 min left',
    );
    await h.settle(tester, rounds: 30);
  });

  testWidgets('hovering the top edge with a mouse reveals the header', (
    tester,
  ) async {
    final h = ReaderHarness(FakeBookDocument(title: 'Emma'));
    await h.pump(tester, size: const Size(400, 800));
    expect(_chrome(tester), 0);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(200, 20)));
    await h.settle(tester, rounds: 3);
    expect(_chrome(tester), 1);
    // × is reachable and works.
    expect(find.byKey(const Key('reader.close')), findsOneWidget);
    await tester.sendEventToBinding(mouse.hover(const Offset(200, 400)));
    await h.settle(tester, rounds: 3);
    expect(_chrome(tester), 0);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('a touch never reveals the header by hover', (tester) async {
    final h = ReaderHarness(FakeBookDocument(title: 'Emma'));
    await h.pump(tester, size: const Size(400, 800));
    final touch = TestPointer(2, PointerDeviceKind.touch);
    await tester.sendEventToBinding(touch.hover(const Offset(200, 20)));
    await h.settle(tester, rounds: 3);
    expect(_chrome(tester), 0);
    await h.settle(tester, rounds: 30);
  });

  for (final theme in [ReaderThemes.ink, ReaderThemes.paper]) {
    testWidgets('golden: header with caption in ${theme.id}', (tester) async {
      tester.view
        ..physicalSize = const Size(400, 120)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: theme.background,
            body: Align(
              alignment: Alignment.topCenter,
              child: ReaderHeader(
                title: 'Pride and Prejudice',
                caption: '34 % · 2 h 10 min left',
                theme: theme,
                onSettings: () {},
                onClose: () {},
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(ReaderHeader),
        matchesGoldenFile('goldens/reader_header_caption_${theme.id}.png'),
      );
    });
  }
}
