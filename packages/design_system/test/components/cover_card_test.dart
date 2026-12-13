import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  Future<MemoryImage> cover(
    WidgetTester tester, {
    Color top = const Color(0xFF8A3B2E),
  }) async {
    late MemoryImage image;
    await tester.runAsync(() async => image = await makeTestCover(top: top));
    return image;
  }

  Future<void> pumpCard(
    WidgetTester tester,
    CoverCard card, {
    double width = 150,
  }) async {
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: SizedBox(width: width, child: card),
        ),
      ),
    );
    await tester.runAsync(() async {
      final image = card.image;
      if (image != null) {
        await precacheImage(image, tester.element(find.byType(GoldenSurface)));
      }
    });
    await tester.pump();
  }

  testWidgets('the cover is 2:3; a started book shows ribbon and %', (
    tester,
  ) async {
    final img = await cover(tester);
    await pumpCard(tester, CoverCard(title: 'T', image: img, progress: 0.43));
    expect(find.text('43%'), findsOneWidget);
    expect(find.byType(Ribbon), findsOneWidget);
    final aspect = tester.getSize(find.byType(AspectRatio));
    expect(aspect, const Size(150, 225));
  });

  testWidgets('not started and finished books have no ribbon and no %', (
    tester,
  ) async {
    final img = await cover(tester);
    for (final p in [null, 0.0, 1.0]) {
      await pumpCard(tester, CoverCard(title: 'T', image: img, progress: p));
      expect(find.byType(Ribbon), findsNothing, reason: '$p');
      expect(find.textContaining('%'), findsNothing, reason: '$p');
    }
  });

  testWidgets('no title text is drawn on a cover that has a picture', (
    tester,
  ) async {
    final img = await cover(tester);
    await pumpCard(
      tester,
      CoverCard(title: 'Moby-Dick', author: 'Herman Melville', image: img),
    );
    expect(find.text('MOBY-DICK'), findsNothing);
    expect(find.text('Herman Melville'), findsNothing);
  });

  testWidgets('without a picture, a tile shows title (caps) and author', (
    tester,
  ) async {
    await pumpCard(
      tester,
      const CoverCard(title: 'Moby-Dick', author: 'Herman Melville'),
    );
    expect(find.text('MOBY-DICK'), findsOneWidget);
    expect(find.text('Herman Melville'), findsOneWidget);
  });

  testWidgets(
    'tapping calls onTap; semantics carry title, author and progress',
    (tester) async {
      var taps = 0;
      final img = await cover(tester);
      await pumpCard(
        tester,
        CoverCard(
          title: 'Moby-Dick',
          author: 'Herman Melville',
          image: img,
          progress: 0.5,
          onTap: () => taps++,
        ),
      );
      await tester.tap(find.byType(CoverCard));
      expect(taps, 1);
      expect(
        find.bySemanticsLabel('Moby-Dick, Herman Melville, 50 percent read'),
        findsOneWidget,
      );
    },
  );

  testWidgets('lifted raises the cover 10 dp', (tester) async {
    final img = await cover(tester);
    await pumpCard(tester, CoverCard(title: 'T', image: img));
    final rest = tester.getTopLeft(find.byType(Image));
    await pumpCard(tester, CoverCard(title: 'T', image: img, lifted: true));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byType(Image)).dy, rest.dy - 10);
  });

  testWidgets('golden: in progress, not started, fallback tile, lifted', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(760, 340)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = await cover(tester);
    final b = await cover(tester, top: const Color(0xFF1F5C6B));
    final card = CoverCard(title: 'x', image: a);
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 150,
                child: CoverCard(title: 'Moby-Dick', image: a, progress: 0.43),
              ),
              const SizedBox(width: 24),
              SizedBox(
                width: 150,
                child: CoverCard(title: 'Dune', image: b),
              ),
              const SizedBox(width: 24),
              const SizedBox(
                width: 150,
                child: CoverCard(
                  title: 'The Count of Monte Cristo',
                  author: 'Alexandre Dumas',
                  progress: 0.1,
                ),
              ),
              const SizedBox(width: 24),
              SizedBox(
                width: 150,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: CoverCard(
                    title: 'Emma',
                    image: b,
                    progress: 0.8,
                    lifted: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      for (final i in [a, b]) {
        await precacheImage(i, tester.element(find.byType(GoldenSurface)));
      }
    });
    await tester.pumpAndSettle();
    expect(card.image, a);
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/cover_card.png'),
    );
  });
}
