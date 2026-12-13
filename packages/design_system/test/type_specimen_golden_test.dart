import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('type specimen: every role and reader font in real type', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(720, 1180)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Widget row(String label, TextStyle style, String text, {Color? color}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              SizedBox(
                width: 110,
                child: Text(
                  label,
                  style: BkText.label.copyWith(color: BkColors.textLo),
                ),
              ),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: style.copyWith(color: color ?? BkColors.textHi),
                ),
              ),
            ],
          ),
        );

    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              row('displayXL', BkText.displayXL, 'CONTINUE 0123'),
              row('display', BkText.display, 'THE GREAT GATSBY'),
              row('statNumber', BkText.statNumber, '1,284 12:40'),
              row('pillTitle', BkText.pillTitle, 'MOBY-DICK; OR, THE WHALE'),
              row('wordmark', BkText.wordmark, 'boooookkkss'),
              row('sectionCaps', BkText.sectionCaps, 'WHERE YOU LEFT OFF'),
              row('vaultWord', BkText.vaultWord, 'ephemeral'),
              row('title', BkText.title, 'A long way to a small, angry planet'),
              row(
                'body',
                BkText.body,
                'The quick brown fox jumps over the lazy dog.',
              ),
              row(
                'bodySmall',
                BkText.bodySmall,
                'Hours remaining, based on 7 sessions',
                color: BkColors.textLo,
              ),
              row('label', BkText.label, '43 %'),
              row(
                'overline',
                BkText.overline,
                'CONTINUE READING FROM PAGE 22',
                color: BkColors.textLo,
              ),
              const SizedBox(height: 16),
              for (final f in ReaderFonts.all)
                row(
                  f.label,
                  f.style(size: 20, lineHeight: 1.4),
                  'It was the best of times',
                ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('goldens/type_specimen.png'),
    );
  });
}
