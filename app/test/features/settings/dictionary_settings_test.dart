import 'dart:io';

import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/settings/dictionary_settings.dart';
import 'package:boooookkkss/main.dart' show BoooookkkssApp;
import 'package:dictionary/dictionary.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../library/library_harness.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  final log = <String>[];
  setUp(log.clear);

  List<Override> overrides(
    DictionaryStatus status, {
    Future<void> Function()? install,
  }) => [
    ...libraryOverrides(),
    dictionaryStatusProvider.overrideWith((ref) => Stream.value(status)),
    dictionarySizeProvider.overrideWith((ref, path) async => 21400000),
    dictionaryInstallProvider.overrideWithValue(
      install ??
          () async {
            log.add('install');
          },
    ),
    dictionaryRemoveProvider.overrideWithValue(() async {
      log.add('remove');
    }),
    wordnetLicenseProvider.overrideWith(
      (ref) async => 'WordNet Release 3.0\nThis software and database...',
    ),
  ];

  Future<void> pump(
    WidgetTester tester,
    DictionaryStatus status, {
    Size size = const Size(412, 915),
    TargetPlatform platform = TargetPlatform.android,
    Future<void> Function()? install,
  }) => pumpLibrary(
    tester,
    size: size,
    overrides: overrides(status, install: install),
    platform: platform,
    location: '/settings',
  );

  String value(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('settings.dictionary.value')))
      .data!;

  testWidgets('bundled (Windows): says so, no action', (tester) async {
    await pump(
      tester,
      const Ready('C:/app/data/wordnet/wordnet-3.0.db', bundled: true),
      size: const Size(1440, 900),
      platform: TargetPlatform.windows,
    );
    expect(find.text('Dictionary'), findsWidgets);
    expect(value(tester), 'WordNet 3.0 · bundled');
    expect(find.byKey(DictionarySettingsGroup.actionKey), findsNothing);
  });

  testWidgets('downloaded: the size and Remove, which removes', (tester) async {
    await pump(tester, const Ready('/data/wordnet.db', bundled: false));
    await tester.pumpAndSettle();
    expect(value(tester), 'Downloaded · 21 MB');
    expect(find.text('Remove'), findsOneWidget);
    await tester.tap(find.byKey(DictionarySettingsGroup.actionKey));
    await tester.pumpAndSettle();
    expect(log, ['remove']);
  });

  testWidgets('not installed: Download with its size, which installs', (
    tester,
  ) async {
    await pump(tester, const NotInstalled());
    expect(value(tester), 'Not on this device');
    expect(find.text('Download · 10 MB'), findsOneWidget);
    await tester.tap(find.byKey(DictionarySettingsGroup.actionKey));
    await tester.pumpAndSettle();
    expect(log, ['install']);
  });

  testWidgets('downloading: percent and a progress bar, no action', (
    tester,
  ) async {
    await pump(tester, const Downloading(4990000, 9981287));
    expect(value(tester), 'Downloading… 50 %');
    expect(find.byKey(DictionarySettingsGroup.progressKey), findsOneWidget);
    expect(find.byKey(DictionarySettingsGroup.actionKey), findsNothing);
  });

  testWidgets('downloading with no known total uses the manifest size', (
    tester,
  ) async {
    await pump(tester, const Downloading(0, null));
    expect(value(tester), 'Downloading… 0 %');
  });

  testWidgets('failed: the reason (a bad checksum is named) and Retry', (
    tester,
  ) async {
    await pump(tester, const Failed('checksum'));
    expect(value(tester), contains('checksum'));
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.byKey(DictionarySettingsGroup.actionKey));
    await tester.pumpAndSettle();
    expect(log, ['install']);
  });

  testWidgets('a failing install does not throw into the UI', (tester) async {
    await pump(
      tester,
      const NotInstalled(),
      install: () async => throw const DictionaryDownloadFailed('network'),
    );
    await tester.tap(find.byKey(DictionarySettingsGroup.actionKey));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The action is available again.
    expect(find.byKey(DictionarySettingsGroup.actionKey), findsOneWidget);
  });

  testWidgets('the licence line, and the Licence link shows the text', (
    tester,
  ) async {
    await pump(tester, const NotInstalled());
    expect(find.text('WordNet 3.0, © Princeton University'), findsOneWidget);
    await tester.tap(find.byKey(DictionarySettingsGroup.licenseKey));
    await tester.pumpAndSettle();
    expect(find.byKey(DictionarySettingsGroup.licenseTextKey), findsOneWidget);
    expect(find.textContaining('WordNet Release 3.0'), findsOneWidget);
  });

  group('goldens', () {
    testWidgets('phone, not installed', (tester) async {
      await pump(tester, const NotInstalled());
      await expectLater(
        find.byType(BoooookkkssApp),
        matchesGoldenFile('goldens/settings_phone.png'),
      );
    });

    testWidgets('desktop, downloaded', (tester) async {
      await pump(
        tester,
        const Ready('/data/wordnet.db', bundled: false),
        size: const Size(1440, 900),
        platform: TargetPlatform.windows,
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(BoooookkkssApp),
        matchesGoldenFile('goldens/settings_desktop.png'),
      );
    });
  });

  test(
    'the licence bundled with the app is the one that ships with the data',
    () {
      expect(
        File('assets/licenses/WORDNET-LICENSE').readAsStringSync(),
        File('../packages/dictionary/assets/WORDNET-LICENSE')
            .readAsStringSync(),
      );
    },
  );

  test('megabytes', () {
    expect(megabytes(9981287), '10 MB');
    expect(megabytes(5400000), '5.4 MB');
    expect(megabytes(21400000), '21 MB');
  });
}
