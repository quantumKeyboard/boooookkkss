import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'lookup_controller.dart';
import 'vocab_providers.dart';
import 'vocab_saver.dart';

/// The row under an entry: **Save to Vault**, or **Saved** with Remove once this word at this place has a card. It
/// belongs to the word in the book, so it is not shown while a synonym is being looked up.
class LookupSaveBar extends ConsumerWidget {
  const LookupSaveBar({
    super.key,
    required this.controller,
    required this.theme,
    required this.saver,
    required this.bookId,
    required this.word,
    required this.start,
    required this.end,
  });

  final LookupController controller;
  final ReaderTheme theme;
  final VocabSaver saver;
  final String bookId;

  /// The word as it reads in the book, and where.
  final String word;
  final Anchor start;
  final Anchor end;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (controller.canGoBack) return const SizedBox.shrink();
    final state = controller.state;
    final lemma = lemmaFor(state, word);
    if (lemma == null) return const SizedBox.shrink();
    final w = trimBookWord(word, start, end);
    final at = w?.start ?? start;
    final cards = ref.watch(bookVocabProvider(bookId)).value ?? const [];
    VocabCard? saved;
    for (final c in cards) {
      final r = c.range;
      if (c.lemma == lemma &&
          r != null &&
          r.start.chapter == at.chapter &&
          r.start.offset == at.offset) {
        saved = c;
      }
    }
    TextStyle label() => BkText.label.copyWith(color: theme.text);
    Widget button(String key, String text, VoidCallback onTap) => TextButton(
      key: Key(key),
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: theme.text.withValues(alpha: 0.12),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s16),
      ),
      child: Text(text, style: label()),
    );
    if (saved == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: button('lookup.save', 'Save to Vault', () async {
          await saver.save(
            word: word,
            start: start,
            end: end,
            entry: state is LookupFound ? state.entry : null,
          );
        }),
      );
    }
    final card = saved;
    return Row(
      children: [
        Text('Saved', key: const Key('lookup.saved'), style: label()),
        const SizedBox(width: BkSpacing.s12),
        button('lookup.remove', 'Remove', () => saver.remove(card)),
      ],
    );
  }
}
