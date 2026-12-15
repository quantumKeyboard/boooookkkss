import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';

import 'vault_logic.dart';

/// Synonyms shown on a card.
const cardSynonyms = 4;

/// One saved word in the Words list (VISUAL_SPEC §5.7): `surface`, a 1 dp `line` border, radius 16, 16 padding, no
/// shadow. The headword in `vaultWord`; the first saved sense; up to four of its synonyms; the sentence with the word
/// in bold behind a 2 dp bar; the book's title in caps.
class WordCard extends StatelessWidget {
  const WordCard({
    super.key,
    required this.card,
    required this.bookTitle,
    required this.onTap,
  });

  final VocabCard card;

  /// The book's title; null when the card has no book or the book is not in this library.
  final String? bookTitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sense = card.snapshot?.senses.firstOrNull;
    final sentence = card.sentence;
    return Pressable(
      onPressed: onTap,
      semanticLabel: card.lemma,
      builder: (context, s) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(BkSpacing.s16),
        decoration: BoxDecoration(
          color: BkColors.surface,
          border: Border.all(color: BkColors.line),
          borderRadius: BorderRadius.circular(BkRadii.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              card.lemma,
              key: const Key('vault.card.word'),
              style: BkText.vaultWord.copyWith(color: BkColors.textHi),
            ),
            if (sense != null) ...[
              const SizedBox(height: BkSpacing.s8),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${sense.pos} · ',
                      style: BkText.body.copyWith(color: BkColors.textLo),
                    ),
                    TextSpan(text: sense.gloss),
                  ],
                ),
                key: const Key('vault.card.gloss'),
                style: BkText.body.copyWith(color: BkColors.textHi),
              ),
              if (sense.synonyms.isNotEmpty) ...[
                const SizedBox(height: BkSpacing.s8),
                Text(
                  'Synonyms: ${sense.synonyms.take(cardSynonyms).join(', ')}',
                  key: const Key('vault.card.synonyms'),
                  style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                ),
              ],
            ],
            if (sentence != null && sentence.isNotEmpty) ...[
              const SizedBox(height: BkSpacing.s8),
              Container(
                padding: const EdgeInsets.only(left: BkSpacing.s8),
                decoration: const BoxDecoration(
                  border: Border(
                    left: BorderSide(color: BkColors.line, width: 2),
                  ),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      for (final p in sentenceParts(sentence, card.word))
                        TextSpan(
                          text: p.text,
                          style: p.bold
                              ? const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: BkColors.textHi,
                                )
                              : null,
                        ),
                    ],
                  ),
                  key: const Key('vault.card.sentence'),
                  style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                ),
              ),
            ],
            if (bookTitle != null) ...[
              const SizedBox(height: BkSpacing.s12),
              Text(
                bookTitle!.toUpperCase(),
                key: const Key('vault.card.book'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BkText.overline.copyWith(color: BkColors.textLo),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
