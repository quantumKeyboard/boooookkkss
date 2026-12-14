import 'package:boooookkkss/features/library/library_screen.dart';
import 'package:boooookkkss/main.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_overrides.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  Future<void> pumpApp(
    WidgetTester tester, {
    required Size size,
    TargetPlatform platform = TargetPlatform.android,
    bool hasPill = true,
    String location = '/',
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.pumpWidget(
      BoooookkkssApp(
        initialLocation: location,
        overrides: appTestOverrides(reading: hasPill ? testReading : null),
      ),
    );
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        final image = (e.widget as Image).image;
        await precacheImage(image, e);
      }
    });
    await tester.pumpAndSettle();
  }

  const phone = Size(412, 915);
  const desktop = Size(1440, 900);

  Future<void> expectTitle(WidgetTester tester, String title) async {
    await tester.pumpAndSettle();
    expect(find.text(title.toUpperCase()), findsOneWidget, reason: title);
  }

  group('phone (Android, 412 dp)', () {
    testWidgets('floating tab bar, search button and pill; no sidebar', (
      tester,
    ) async {
      await pumpApp(tester, size: phone);
      expect(find.byType(FloatingTabBar), findsOneWidget);
      expect(find.byType(ContinuePill), findsOneWidget);
      expect(find.byType(SideNav), findsNothing);
      expect(find.bySemanticsLabel('Search'), findsOneWidget);
    });

    testWidgets('every destination can be reached', (tester) async {
      await pumpApp(tester, size: phone);
      await expectTitle(tester, 'Home');
      for (final tab in ['Library', 'Vault', 'Stats', 'Home']) {
        await tester.tap(
          find.descendant(
            of: find.byType(FloatingTabBar),
            matching: find.text(tab),
          ),
        );
        if (tab == 'Library') {
          // The phone Library has no title: its top bar is the logo and the + / … pill.
          await tester.pumpAndSettle();
          expect(find.byKey(LibraryScreen.addFolderKey), findsOneWidget);
        } else {
          await expectTitle(tester, tab);
        }
      }
      await tester.tap(find.bySemanticsLabel('Search'));
      await expectTitle(tester, 'Search');
      await tester.tap(find.bySemanticsLabel('Back'));
      await expectTitle(tester, 'Home');
      await tester.tap(find.bySemanticsLabel('Settings'));
      await expectTitle(tester, 'Settings');
    });

    testWidgets('the pill is hidden when nothing is in progress', (
      tester,
    ) async {
      await pumpApp(tester, size: phone, hasPill: false);
      expect(find.byType(ContinuePill), findsNothing);
      expect(find.byType(FloatingTabBar), findsOneWidget);
    });

    testWidgets('the shell reports the space under the content (172 / 88)', (
      tester,
    ) async {
      await pumpApp(tester, size: phone);
      final withPill = MediaQuery.paddingOf(tester.element(find.text('HOME')))
          .bottom;
      expect(withPill, 172);
      await tester.pumpWidget(const SizedBox()); // a fresh ProviderScope
      await pumpApp(tester, size: phone, hasPill: false);
      expect(
        MediaQuery.paddingOf(tester.element(find.text('HOME'))).bottom,
        88,
      );
    });

    testWidgets('golden: Home at 412 × 915', (tester) async {
      await pumpApp(tester, size: phone);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/shell_phone.png'),
      );
    });
  });

  group('desktop (Windows, 1440 dp)', () {
    testWidgets('sidebar and pill; no tab bar', (tester) async {
      await pumpApp(tester, size: desktop, platform: TargetPlatform.windows);
      expect(find.byType(SideNav), findsOneWidget);
      expect(tester.getSize(find.byType(SideNav)).width, 248);
      expect(find.byType(ContinuePill), findsOneWidget);
      expect(find.byType(FloatingTabBar), findsNothing);
      // The pill is centred in the content area and at most 560 wide.
      final pill = tester.getRect(find.byType(ContinuePill));
      expect(pill.width, 560);
      expect(pill.center.dx, 248 + (1440 - 248) / 2);
      expect(pill.bottom, 900 - 24);
    });

    testWidgets('every destination can be reached', (tester) async {
      await pumpApp(tester, size: desktop, platform: TargetPlatform.windows);
      await expectTitle(tester, 'Home');
      for (final tab in ['Library', 'Vault', 'Stats', 'Home']) {
        await tester.tap(
          find.descendant(of: find.byType(SideNav), matching: find.text(tab)),
        );
        await expectTitle(tester, tab);
      }
      await tester.tap(
        find.descendant(
          of: find.byType(SideNav),
          matching: find.text('Search'),
        ),
      );
      await expectTitle(tester, 'Search');
      await tester.tap(
        find.descendant(
          of: find.byType(SideNav),
          matching: find.text('Settings'),
        ),
      );
      await expectTitle(tester, 'Settings');
    });

    testWidgets('the sidebar stays 248 wide in a narrow window', (
      tester,
    ) async {
      await pumpApp(
        tester,
        size: const Size(700, 900),
        platform: TargetPlatform.windows,
      );
      expect(tester.getSize(find.byType(SideNav)).width, 248);
      expect(tester.getRect(find.byType(ContinuePill)).width, 700 - 248 - 64);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an Android tablet (900 dp) gets the desktop layout', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(900, 700));
      expect(find.byType(SideNav), findsOneWidget);
      expect(find.byType(FloatingTabBar), findsNothing);
    });

    testWidgets('golden: Home at 1440 × 900', (tester) async {
      await pumpApp(tester, size: desktop, platform: TargetPlatform.windows);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/shell_desktop.png'),
      );
    });
  });
}
