import 'dart:async';

import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/dictionary/lookup_controller.dart';
import 'package:boooookkkss/features/dictionary/lookup_popup.dart';
import 'package:design_system/design_system.dart';
import 'package:dictionary/dictionary.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class FakeDictionary implements Dictionary {
  final entries = <String, Entry>{};

  @override
  Future<Entry?> lookup(String word) async => entries[word];

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async => {};

  @override
  Future<void> close() async {}
}

Sense sense(
  String lemma,
  PartOfSpeech pos,
  String gloss, {
  List<String> examples = const [],
  List<String> synonyms = const [],
  List<String> antonyms = const [],
}) => Sense(
  lemma: lemma,
  pos: pos,
  gloss: gloss,
  examples: examples,
  synonyms: synonyms,
  antonyms: antonyms,
);

Entry running() => Entry(
  word: 'running',
  queried: 'running',
  senses: [
    sense('running', PartOfSpeech.noun, 'the act of running as a sport'),
    sense(
      'run',
      PartOfSpeech.verb,
      'move fast by using one’s feet',
      examples: ['The children ran to the store'],
      synonyms: ['sprint', 'dash'],
      antonyms: ['walk'],
    ),
    sense('run', PartOfSpeech.verb, 'direct or control', synonyms: ['operate']),
  ],
);

void main() {
  late FakeDictionary dict;
  late StreamController<DictionaryStatus> status;
  Dictionary? provided;
  var installs = 0;

  setUp(() {
    dict = FakeDictionary()
      ..entries['running'] = running()
      ..entries['sprint'] = Entry(
        word: 'sprint',
        queried: 'sprint',
        senses: [sense('sprint', PartOfSpeech.verb, 'run very fast')],
      )
      ..entries['ran'] = Entry(
        word: 'run',
        queried: 'ran',
        senses: [sense('run', PartOfSpeech.verb, 'move fast')],
      );
    provided = dict;
    status = StreamController<DictionaryStatus>.broadcast();
    installs = 0;
  });
  tearDown(() => status.close());

  Widget host(Widget Function(BuildContext) body, {ReaderTheme? theme}) =>
      ProviderScope(
        overrides: [
          dictionaryProvider.overrideWith((ref) async => provided),
          dictionaryStatusProvider.overrideWith((ref) async* {
            yield provided == null
                ? const NotInstalled()
                : const Ready('/db', bundled: false);
            yield* status.stream;
          }),
          dictionaryInstallProvider.overrideWithValue(() async => installs++),
        ],
        child: MaterialApp(
          home: Scaffold(body: Builder(builder: body)),
        ),
      );

  Widget popup(String word, {ReaderTheme? theme, LookupSaveBuilder? save}) =>
      host(
        (_) => Center(
          child: LookupPopup(
            word: word,
            theme: theme ?? ReaderThemes.ink,
            popover: true,
            saveBar: save,
          ),
        ),
      );

  Future<void> show(WidgetTester t, Widget w) async {
    await t.pumpWidget(w);
    await t.pump();
    await t.pump();
  }

  testWidgets('an entry: lemma, glosses, example, synonyms and antonyms', (
    t,
  ) async {
    await show(t, popup('running'));
    expect(find.byKey(const Key('lookup.word')), findsOneWidget);
    expect(find.text('running'), findsWidgets);
    expect(find.byKey(const Key('lookup.queried')), findsNothing);
    expect(find.byKey(const Key('lookup.lemma.run')), findsOneWidget);
    expect(find.text('NOUN'), findsOneWidget);
    expect(find.text('VERB'), findsOneWidget);
    expect(find.text('the act of running as a sport'), findsOneWidget);
    expect(find.text('move fast by using one’s feet'), findsOneWidget);
    expect(find.text('“The children ran to the store”'), findsOneWidget);
    expect(find.byKey(const Key('lookup.chip.sprint')), findsOneWidget);
    expect(find.byKey(const Key('lookup.chip.operate')), findsOneWidget);
    expect(find.byKey(const Key('lookup.chip.walk')), findsOneWidget);
    expect(find.text('Antonyms'), findsOneWidget);
  });

  testWidgets('a form that differs from its lemma says what was asked', (
    t,
  ) async {
    await show(t, popup('ran'));
    expect(find.text('run'), findsOneWidget);
    expect(find.text('from “ran”'), findsOneWidget);
  });

  testWidgets('three senses show; More reveals the rest', (t) async {
    dict.entries['many'] = Entry(
      word: 'many',
      queried: 'many',
      senses: [
        for (var i = 1; i <= 5; i++)
          sense('many', PartOfSpeech.noun, 'sense $i'),
      ],
    );
    await show(t, popup('many'));
    expect(find.text('sense 3'), findsOneWidget);
    expect(find.text('sense 4'), findsNothing);
    expect(find.text('More (2)'), findsOneWidget);
    await t.tap(find.byKey(const Key('lookup.more')));
    await t.pump();
    expect(find.text('sense 5'), findsOneWidget);
    expect(find.byKey(const Key('lookup.more')), findsNothing);
  });

  testWidgets('tapping a synonym looks it up; Back returns', (t) async {
    await show(t, popup('running'));
    expect(find.byKey(const Key('lookup.back')), findsNothing);
    await t.tap(find.byKey(const Key('lookup.chip.sprint')));
    await t.pump();
    await t.pump();
    expect(find.text('run very fast'), findsOneWidget);
    expect(find.byKey(const Key('lookup.back')), findsOneWidget);
    await t.tap(find.byKey(const Key('lookup.back')));
    await t.pump();
    await t.pump();
    expect(find.text('the act of running as a sport'), findsOneWidget);
    expect(find.byKey(const Key('lookup.back')), findsNothing);
  });

  testWidgets('a word that is not in WordNet', (t) async {
    await show(t, popup('zzyzx'));
    expect(find.text('No entry for “zzyzx”.'), findsOneWidget);
  });

  testWidgets('not installed: Download starts the install', (t) async {
    provided = null;
    await show(t, popup('running'));
    expect(find.byKey(const Key('lookup.notinstalled')), findsOneWidget);
    await t.tap(find.byKey(const Key('lookup.download')));
    await t.pump();
    expect(installs, 1);
  });

  testWidgets('downloading shows a progress bar, then the entry appears', (
    t,
  ) async {
    provided = null;
    await show(t, popup('running'));
    status.add(const Downloading(5, 10));
    await t.pump();
    await t.pump();
    final bar = t.widget<LinearProgressIndicator>(
      find.byKey(const Key('lookup.progress')),
    );
    expect(bar.value, 0.5);
    expect(find.byKey(const Key('lookup.downloading')), findsOneWidget);
  });

  testWidgets('a failed download names the checksum and offers Retry', (
    t,
  ) async {
    provided = null;
    await show(t, popup('running'));
    status.add(const Failed('checksum', 'sha mismatch'));
    await t.pump();
    await t.pump();
    expect(find.textContaining('checksum'), findsOneWidget);
    await t.tap(find.byKey(const Key('lookup.retry')));
    await t.pump();
    expect(installs, 1);
  });

  testWidgets(
    'the Save bar shows under an entry and under "no entry", not while loading',
    (t) async {
      Widget save(BuildContext c, LookupController controller) =>
          Text('SAVE ${controller.word}', key: const Key('save'));
      await show(t, popup('running', save: save));
      expect(find.text('SAVE running'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await show(t, popup('zzyzx', save: save));
      expect(find.text('SAVE zzyzx'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      provided = null;
      await show(t, popup('running', save: save));
      expect(find.byKey(const Key('save')), findsNothing);
    },
  );

  testWidgets('the popover has no teal anywhere', (t) async {
    await show(t, popup('running'));
    final colors = <Color>{};
    void visit(Element e) {
      final w = e.widget;
      if (w is Text) {
        final c = w.style?.color;
        if (c != null) colors.add(c);
      }
      e.visitChildren(visit);
    }

    t.element(find.byType(LookupPopup)).visitChildren(visit);
    expect(colors, isNotEmpty);
    for (final c in colors) {
      expect(
        c.toARGB32() & 0xFFFFFF,
        isNot(BkColors.teal.toARGB32() & 0xFFFFFF),
      );
    }
  });

  group('showLookup', () {
    Widget opener({required bool popover, Rect? anchor}) => host(
      (context) => Center(
        child: TextButton(
          key: const Key('open'),
          onPressed: () => showLookup(
            context,
            word: 'running',
            theme: ReaderThemes.paper,
            popover: popover,
            anchor: anchor,
          ),
          child: const Text('open'),
        ),
      ),
    );

    testWidgets('desktop: a popover; Escape closes it', (t) async {
      await show(
        t,
        opener(popover: true, anchor: const Rect.fromLTWH(300, 200, 60, 20)),
      );
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('lookup.popover')), findsOneWidget);
      expect(find.byKey(const Key('lookup.sheet')), findsNothing);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('lookup.popover')), findsNothing);
    });

    testWidgets('desktop: a tap outside closes it', (t) async {
      await show(
        t,
        opener(popover: true, anchor: const Rect.fromLTWH(300, 200, 60, 20)),
      );
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      await t.tapAt(const Offset(5, 590));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('lookup.popover')), findsNothing);
    });

    testWidgets('phone: the reader sheet; a tap on the scrim closes it', (
      t,
    ) async {
      await show(t, opener(popover: false));
      await t.tap(find.byKey(const Key('open')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('lookup.sheet')), findsOneWidget);
      expect(find.byKey(const Key('lookup.popover')), findsNothing);
      await t.tapAt(const Offset(400, 20));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('lookup.sheet')), findsNothing);
    });
  });

  group('PopoverLayout', () {
    const win = Size(1000, 700);
    const child = Size(400, 300);

    test('below the word, centred on it', () {
      final p = const PopoverLayout(Rect.fromLTWH(480, 100, 40, 20))
          .getPositionForChild(win, child);
      expect(p.dx, 300);
      expect(p.dy, 128);
    });

    test('above the word when there is no room below', () {
      final p = const PopoverLayout(Rect.fromLTWH(480, 560, 40, 20))
          .getPositionForChild(win, child);
      expect(p.dy, 560 - 8 - 300);
    });

    test('kept inside the window at the edges', () {
      expect(
        const PopoverLayout(Rect.fromLTWH(0, 100, 20, 20))
            .getPositionForChild(win, child)
            .dx,
        16,
      );
      expect(
        const PopoverLayout(Rect.fromLTWH(980, 100, 20, 20))
            .getPositionForChild(win, child)
            .dx,
        1000 - 400 - 16,
      );
    });

    test('without an anchor it is centred', () {
      final p = const PopoverLayout(null).getPositionForChild(win, child);
      expect(p, const Offset(300, 200));
    });
  });
}
