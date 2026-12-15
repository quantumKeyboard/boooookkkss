import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/dictionary/lookup_popup.dart';
import 'package:design_system/design_system.dart';
import 'package:dictionary/dictionary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final class _Dict implements Dictionary {
  @override
  Future<Entry?> lookup(String word) async => Entry(
    word: 'running',
    queried: 'running',
    senses: const [
      Sense(
        lemma: 'running',
        pos: PartOfSpeech.noun,
        gloss: 'the act of running as a form of exercise',
        examples: [],
        synonyms: [],
        antonyms: [],
      ),
      Sense(
        lemma: 'run',
        pos: PartOfSpeech.verb,
        gloss: 'move fast by using one’s feet, with one foot off the ground at any given time',
        examples: ['The children ran to the store'],
        synonyms: ['sprint', 'dash'],
        antonyms: ['walk'],
      ),
      Sense(
        lemma: 'run',
        pos: PartOfSpeech.verb,
        gloss: 'direct or control; projects, businesses, etc.',
        examples: [],
        synonyms: ['operate'],
        antonyms: [],
      ),
    ],
  );

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async => {};

  @override
  Future<void> close() async {}
}

void main() {
  Future<void> golden(
    WidgetTester t,
    ReaderTheme theme,
    String name, {
    bool popover = true,
  }) async {
    t.view.physicalSize = popover ? const Size(480, 640) : const Size(400, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          dictionaryProvider.overrideWith((ref) async => _Dict()),
          dictionaryStatusProvider.overrideWith(
            (ref) => Stream.value(const Ready('/db', bundled: false)),
          ),
          dictionaryInstallProvider.overrideWithValue(() async {}),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: theme.background,
            body: Align(
              alignment: popover ? Alignment.topCenter : Alignment.bottomCenter,
              child: Padding(
                padding: popover
                    ? const EdgeInsets.only(top: 24)
                    : EdgeInsets.zero,
                child: LookupPopup(
                  word: 'running',
                  theme: theme,
                  popover: popover,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump();
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  testWidgets(
    'golden: popover, Ink',
    (t) => golden(t, ReaderThemes.ink, 'lookup_popover_ink'),
  );
  testWidgets(
    'golden: popover, Paper',
    (t) => golden(t, ReaderThemes.paper, 'lookup_popover_paper'),
  );
  testWidgets(
    'golden: sheet, Ink',
    (t) => golden(t, ReaderThemes.ink, 'lookup_sheet_ink', popover: false),
  );
}
