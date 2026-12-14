import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride, TargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;

void main() {
  setUpAll(loadDesignSystemFonts);

  List<SideNavDestination> destinations({
    List<SideNavShelf> shelves = const [],
  }) => [
    const SideNavDestination(icon: Icons.home_outlined, label: 'Home'),
    SideNavDestination(
      icon: Icons.menu_book_outlined,
      label: 'Library',
      shelves: shelves,
    ),
    const SideNavDestination(icon: Icons.bookmarks_outlined, label: 'Vault'),
    const SideNavDestination(icon: Icons.insights_outlined, label: 'Stats'),
  ];

  Widget nav({
    int selected = 1,
    bool settingsSelected = false,
    ValueChanged<int>? onSelected,
    VoidCallback? onSearch,
    VoidCallback? onSettings,
    List<SideNavShelf> shelves = const [],
    double height = 700,
  }) => goldenApp(
    SizedBox(
      height: height,
      child: SideNav(
        destinations: destinations(shelves: shelves),
        selectedIndex: selected,
        settingsSelected: settingsSelected,
        onSelected: onSelected ?? (_) {},
        onSearch: onSearch ?? () {},
        onSettings: onSettings ?? () {},
      ),
    ),
  );

  testWidgets('is 248 wide at any height', (tester) async {
    await tester.pumpWidget(nav(height: 400));
    expect(tester.getSize(find.byType(SideNav)), const Size(248, 400));
  });

  testWidgets('destinations, search and settings report taps', (tester) async {
    final picked = <int>[];
    var searched = 0, settings = 0;
    await tester.pumpWidget(
      nav(
        onSelected: picked.add,
        onSearch: () => searched++,
        onSettings: () => settings++,
      ),
    );
    await tester.tap(find.text('Stats'));
    await tester.tap(find.text('Search'));
    await tester.tap(find.text('Settings'));
    expect(picked, [3]);
    expect(searched, 1);
    expect(settings, 1);
  });

  testWidgets('shelves list under Library, with counts, and are tappable', (
    tester,
  ) async {
    var tapped = '';
    await tester.pumpWidget(
      nav(
        shelves: [
          SideNavShelf(
            name: 'Fiction / Classics',
            count: 42,
            onTap: () => tapped = 'classics',
          ),
          const SideNavShelf(name: 'Philosophy', count: 7, selected: true),
        ],
      ),
    );
    expect(find.text('SHELVES'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    final libraryY = tester.getTopLeft(find.text('Library')).dy;
    final shelfY = tester.getTopLeft(find.text('Fiction / Classics')).dy;
    final vaultY = tester.getTopLeft(find.text('Vault')).dy;
    expect(shelfY, greaterThan(libraryY));
    expect(shelfY, lessThan(vaultY));
    await tester.tap(find.text('Fiction / Classics'));
    expect(tapped, 'classics');
  });

  testWidgets('a long shelf list scrolls while Settings stays pinned', (
    tester,
  ) async {
    await tester.pumpWidget(
      nav(
        height: 500,
        shelves: [
          for (var i = 0; i < 40; i++) SideNavShelf(name: 'Shelf $i', count: i),
        ],
      ),
    );
    final settingsBefore = tester.getTopLeft(find.text('Settings'));
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Settings')), settingsBefore);
    expect(tester.takeException(), isNull);
    expect(
      find.text('Shelf 39'),
      findsNothing,
    ); // still off-screen, list is lazy-free but clipped
  }, skip: false);

  testWidgets('hovering a row shows the hover fill', (tester) async {
    // Hover highlights are only shown in "traditional" (mouse/keyboard) mode, the desktop default.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.pumpWidget(nav());
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Vault')));
    await tester.pump();
    final row = find.ancestor(
      of: find.text('Vault'),
      matching: find.byType(AnimatedContainer),
    );
    final deco =
        tester.widget<AnimatedContainer>(row).decoration as BoxDecoration;
    expect(deco.color, BkColors.textHi.withValues(alpha: 0.06));
  });

  testWidgets('golden: Library active with shelves; Settings active', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(540, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final shelves = [
      const SideNavShelf(name: 'Fiction / Classics', count: 42),
      const SideNavShelf(name: 'Fiction / Modern', count: 18, selected: true),
      const SideNavShelf(name: 'Philosophy', count: 7),
      const SideNavShelf(name: 'Computer Science', count: 120),
    ];
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          padding: 0,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 700,
                child: SideNav(
                  destinations: destinations(shelves: shelves),
                  selectedIndex: 1,
                  onSelected: (_) {},
                  onSearch: () {},
                  onSettings: () {},
                ),
              ),
              SizedBox(
                height: 700,
                child: SideNav(
                  destinations: destinations(),
                  selectedIndex: 0,
                  settingsSelected: true,
                  onSelected: (_) {},
                  onSearch: () {},
                  onSettings: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/side_nav.png'),
    );
  });
}
