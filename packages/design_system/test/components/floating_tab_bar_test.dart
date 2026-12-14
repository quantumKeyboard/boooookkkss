import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;

void main() {
  setUpAll(loadDesignSystemFonts);

  const items = [
    TabItem(icon: Icons.home_outlined, label: 'Home'),
    TabItem(icon: Icons.menu_book_outlined, label: 'Library'),
    TabItem(icon: Icons.bookmarks_outlined, label: 'Vault'),
    TabItem(icon: Icons.insights_outlined, label: 'Stats'),
  ];

  Widget bar({
    int selected = 0,
    ValueChanged<int>? onSelected,
    VoidCallback? onSearch,
    double width = 412,
  }) => goldenApp(
    GoldenSurface(
      padding: 0,
      child: SizedBox(
        width: width,
        child: FloatingTabBar(
          items: items,
          selectedIndex: selected,
          onSelected: onSelected ?? (_) {},
          onSearch: onSearch ?? () {},
        ),
      ),
    ),
  );

  testWidgets('at 412 dp the bar is 304 wide and 64 high, search is 64', (
    tester,
  ) async {
    await tester.pumpWidget(bar());
    final bg = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).borderRadius ==
              BorderRadius.circular(BkRadii.button) &&
          (w.decoration as BoxDecoration).color == BkColors.surface2,
    );
    expect(tester.getSize(bg.first), const Size(304, 64));
    expect(tester.getSize(find.bySemanticsLabel('Search')), const Size(64, 64));
  });

  testWidgets('tapping a tab or search reports it', (tester) async {
    final tapped = <int>[];
    var searched = 0;
    await tester.pumpWidget(
      bar(onSelected: tapped.add, onSearch: () => searched++),
    );
    await tester.tap(find.text('Vault'));
    await tester.tap(find.text('Home'));
    await tester.tap(find.bySemanticsLabel('Search'));
    expect(tapped, [2, 0]);
    expect(searched, 1);
  });

  testWidgets('the active tab is marked selected for screen readers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(bar(selected: 1));
    expect(
      tester.getSemantics(find.bySemanticsLabel('Library')),
      matchesSemantics(
        label: 'Library',
        isButton: true,
        isSelected: true,
        isEnabled: true,
        hasEnabledState: true,
        hasSelectedState: true,
        isFocusable: true,
        hasTapAction: true,
        hasFocusAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('labels do not overflow at text scale 1.3 on a 360 dp phone', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: bar(width: 360),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: each tab active, plus the pressed search button', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(412, 400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          padding: 0,
          child: SizedBox(
            width: 412,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 4; i++) ...[
                  const SizedBox(height: 12),
                  FloatingTabBar(
                    items: items,
                    selectedIndex: i,
                    onSelected: (_) {},
                    onSearch: () {},
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Search').last),
    );
    await tester.pump();
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/floating_tab_bar.png'),
    );
    await gesture.up();
  });
}
