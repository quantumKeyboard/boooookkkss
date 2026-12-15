import 'package:boooookkkss/features/reader/reader_shortcuts.dart';
import 'package:boooookkkss/features/reader/reader_sheet.dart';
import 'package:boooookkkss/features/reader/toc_sheet.dart';
import 'package:boooookkkss/features/settings/reading_settings.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('End goes to the end of the book and Home back to the start', (
    tester,
  ) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    final start = h.position!;
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await h.settle(tester, rounds: 6);
    expect(h.position!.chapter, 2, reason: 'the last chapter');
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await h.settle(tester, rounds: 6);
    expect(h.position!.chapter, start.chapter);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('+ and - step the text size along the sheet steps', (
    tester,
  ) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    final before = h.state!.prefs.sizePt;
    final i = readerSizeSteps.indexOf(before);
    expect(i, isNonNegative, reason: 'the default is one of the steps');
    await tester.sendKeyEvent(LogicalKeyboardKey.equal);
    await h.settle(tester, rounds: 8);
    expect(h.state!.prefs.sizePt, readerSizeSteps[i + 1]);
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await h.settle(tester, rounds: 8);
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await h.settle(tester, rounds: 8);
    expect(h.state!.prefs.sizePt, readerSizeSteps[i - 1]);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('Ctrl+T opens the contents', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await h.settle(tester, rounds: 6);
    expect(find.byType(TocSheet), findsOneWidget);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('Settings > Reading lists every shortcut', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ReadingSettingsGroup()),
        ),
      ),
    );
    for (final s in readerShortcuts) {
      expect(find.text(s.keys), findsOneWidget);
      expect(find.text(s.does), findsOneWidget);
    }
  });
}
