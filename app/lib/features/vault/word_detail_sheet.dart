import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';

import '../annotations/annotations_sheet.dart' show chromeSheetTheme;
import 'vault_logic.dart';

/// What a tap on a card opens: every saved sense, the sentence, **Open in book** and **Remove**.
class WordDetailSheet extends StatelessWidget {
  const WordDetailSheet({
    super.key,
    required this.card,
    required this.bookTitle,
    required this.bookOnDevice,
    required this.onOpen,
    required this.onRemove,
    this.message,
  });

  final VocabCard card;
  final String? bookTitle;

  /// Whether the book's file is on this device (Open in book needs it).
  final bool bookOnDevice;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  /// A line under the buttons (why Open in book did not work).
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = chromeSheetTheme;
    final canOpen = card.bookId != null && card.range != null && bookOnDevice;
    Widget button(String key, String label, VoidCallback? onTap) => TextButton(
      key: Key(key),
      onPressed: onTap,
      style: TextButton.styleFrom(
        backgroundColor: theme.text.withValues(
          alpha: onTap == null ? 0.05 : 0.12,
        ),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s20),
        minimumSize: const Size(0, 44),
      ),
      child: Text(
        label,
        style: BkText.label.copyWith(
          color: onTap == null ? theme.dim : theme.text,
        ),
      ),
    );
    final senses = card.snapshot?.senses ?? const <VocabSense>[];
    return BottomSheetSurface(
      key: const Key('vault.detail'),
      color: theme.surface,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              card.lemma,
              key: const Key('vault.detail.word'),
              style: BkText.vaultWord.copyWith(color: theme.text),
            ),
            if (card.word.toLowerCase() != card.lemma)
              Text(
                'saved as “${card.word}”',
                style: BkText.bodySmall.copyWith(color: theme.dim),
              ),
            if (senses.isEmpty) ...[
              const SizedBox(height: BkSpacing.s12),
              Text(
                'No definition was saved with this word.',
                key: const Key('vault.detail.nosense'),
                style: BkText.body.copyWith(color: theme.dim),
              ),
            ],
            for (var i = 0; i < senses.length; i++) ...[
              const SizedBox(height: BkSpacing.s16),
              Text(
                '${senses[i].pos.toUpperCase()}  ${i + 1}',
                style: BkText.overline.copyWith(color: theme.dim),
              ),
              const SizedBox(height: BkSpacing.s4),
              Text(
                senses[i].gloss,
                key: Key('vault.detail.sense.$i'),
                style: BkText.body.copyWith(color: theme.text),
              ),
              if (senses[i].synonyms.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: BkSpacing.s4),
                  child: Text(
                    'Synonyms: ${senses[i].synonyms.join(', ')}',
                    style: BkText.bodySmall.copyWith(color: theme.dim),
                  ),
                ),
            ],
            if (card.sentence != null && card.sentence!.isNotEmpty) ...[
              const SizedBox(height: BkSpacing.s16),
              Container(
                padding: const EdgeInsets.only(left: BkSpacing.s8),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: theme.text.withValues(alpha: 0.2),
                      width: 2,
                    ),
                  ),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      for (final p in sentenceParts(card.sentence!, card.word))
                        TextSpan(
                          text: p.text,
                          style: p.bold
                              ? TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: theme.text,
                                )
                              : null,
                        ),
                    ],
                  ),
                  key: const Key('vault.detail.sentence'),
                  style: BkText.body.copyWith(color: theme.dim),
                ),
              ),
            ],
            if (bookTitle != null) ...[
              const SizedBox(height: BkSpacing.s12),
              Text(
                bookTitle!.toUpperCase(),
                key: const Key('vault.detail.book'),
                style: BkText.overline.copyWith(color: theme.dim),
              ),
            ],
            const SizedBox(height: BkSpacing.s20),
            Wrap(
              spacing: BkSpacing.s12,
              runSpacing: BkSpacing.s8,
              children: [
                button(
                  'vault.detail.open',
                  'Open in book',
                  canOpen ? onOpen : null,
                ),
                button('vault.detail.remove', 'Remove', onRemove),
              ],
            ),
            if (!canOpen && card.bookId != null)
              Padding(
                padding: const EdgeInsets.only(top: BkSpacing.s12),
                child: Text(
                  card.range == null
                      ? 'This word was saved without a place in the book.'
                      : 'This book is not on this device.',
                  key: const Key('vault.detail.notondevice'),
                  style: BkText.bodySmall.copyWith(color: theme.dim),
                ),
              ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: BkSpacing.s12),
                child: Text(
                  message!,
                  key: const Key('vault.detail.message'),
                  style: BkText.bodySmall.copyWith(color: theme.dim),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
