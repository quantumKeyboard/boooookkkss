import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:design_system_gallery/main.dart';
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

/// F-DS-03: the gallery shows every component. Run: `cd packages/design_system/example && flutter test`.
void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('the gallery lists every component', (tester) async {
    tester.view
      ..physicalSize = const Size(1440, 20000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const GalleryApp());
    await tester.pump();
    for (final type in <Type>[
      RoundIconButton,
      SectionCaps,
      OrnamentDivider,
      GradientProgressBar,
      Ribbon,
      CoverCard,
      StatTile,
      ContinuePill,
      BottomSheetSurface,
      FloatingTabBar,
      SideNav,
      BarChart,
      LineChart,
      SegmentedChips<String>,
    ]) {
      expect(find.byType(type), findsWidgets, reason: '$type');
    }
    expect(tester.takeException(), isNull);
  });
}
