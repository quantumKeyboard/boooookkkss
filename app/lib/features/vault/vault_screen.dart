import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shell/form_factor.dart';
import '../../shell/screen_top_bar.dart';
import '../annotations/annotations_sheet.dart' show chromeSheetTheme;
import '../annotations/export_footer.dart';
import '../library/organise.dart' show LibraryChip;
import '../reader/toc_sheet.dart' show showReaderSheet;
import '../reader/reader_providers.dart';
import 'notes_section.dart';
import 'open_in_book.dart';
import '../common/pending_deletes.dart';
import 'vault_providers.dart';
import 'vocab_delete.dart';
import 'word_card.dart';
import 'word_detail_sheet.dart';

/// The Vault: saved words as cards, and (T617) every note of every book. A **Words | Notes** switch under the title.
class VaultScreen extends ConsumerWidget {
  const VaultScreen({super.key});

  /// The search field of the Words section.
  static const searchKey = Key('vault.search');

  /// The tab that shows [section].
  static Key tabKey(VaultSection section) => Key('vault.tab.${section.name}');

  /// The chip of [bookId] in the Words section's book filter.
  static Key bookChipKey(String bookId) => Key('vault.chip.$bookId');

  /// The card of saved word [id].
  static Key cardKey(String id) => Key('vault.card.$id');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(formFactorProvider) == FormFactor.phone;
    final section = ref.watch(vaultSectionProvider);
    final gutter = phone ? BkSpacing.phoneGutter : 0.0;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ScreenTopBar(title: 'Vault'),
          Padding(
            padding: EdgeInsets.fromLTRB(gutter, 0, gutter, BkSpacing.s12),
            child: Row(
              children: [
                for (final s in VaultSection.values) ...[
                  LibraryChip(
                    key: VaultScreen.tabKey(s),
                    label: s == VaultSection.words ? 'Words' : 'Notes',
                    selected: s == section,
                    onTap: () => ref.read(vaultSectionProvider.notifier).set(s),
                  ),
                  const SizedBox(width: BkSpacing.s8),
                ],
              ],
            ),
          ),
          Expanded(
            child: switch (section) {
              VaultSection.words => WordsSection(gutter: gutter),
              VaultSection.notes => NotesSection(gutter: gutter),
            },
          ),
        ],
      ),
    );
  }
}

/// The Words section: search, book chips, the cards.
class WordsSection extends ConsumerStatefulWidget {
  const WordsSection({super.key, required this.gutter});

  final double gutter;

  @override
  ConsumerState<WordsSection> createState() => _WordsSectionState();
}

class _WordsSectionState extends ConsumerState<WordsSection> {
  late final TextEditingController _query;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: ref.read(vaultQueryProvider));
  }

  /// A card swiped away is hidden at once and written after the undo window (T725).
  Future<void> _swipeAway(VocabCard c) async {
    final db = await ref.read(appDatabaseProvider.future);
    if (!mounted) return;
    deleteVocabWithUndo(context, ref, c, db.vocab, bottomInset: _snackInset());
  }

  double _snackInset() =>
      ref.read(formFactorProvider) == FormFactor.phone ? 172 : 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _openDetail(VocabCard card) async {
    final titles = ref.read(bookTitlesProvider);
    await showReaderSheet<void>(
      context,
      chromeSheetTheme,
      _DetailHost(card: card, bookTitle: titles[card.bookId]),
      aboveShell: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allVocabProvider);
    final pending = ref.watch(pendingDeletesProvider);
    final cards = [
      for (final c in ref.watch(visibleVocabProvider))
        if (!pending.contains(c.id)) c,
    ];
    final titles = ref.watch(bookTitlesProvider);
    final bookFilter = ref.watch(vaultBookFilterProvider);
    final saved = all.value ?? const <VocabCard>[];
    final gutter = widget.gutter;
    // Books that have saved words, newest saved first.
    final bookIds = <String>{
      for (final c in saved)
        if (c.bookId != null && titles.containsKey(c.bookId)) c.bookId!,
    };
    final bottom = MediaQuery.paddingOf(context).bottom;

    Widget body;
    if (all.isLoading && saved.isEmpty) {
      body = const SizedBox.expand();
    } else if (saved.isEmpty) {
      body = const _EmptyWords();
    } else if (cards.isEmpty) {
      body = Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Text(
          'No saved word matches.',
          key: const Key('vault.nomatch'),
          style: BkText.body.copyWith(color: BkColors.textLo),
        ),
      );
    } else {
      body = ListView.separated(
        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, bottom + 24),
        itemCount: cards.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: BkSpacing.s12),
        itemBuilder: (context, i) {
          if (i == cards.length) {
            // At the end of the list, so the floating bars never cover it.
            return const ExportFooter(
              key: Key('vault.words.footer'),
              theme: chromeSheetTheme,
              scope: ExportScope.words,
            );
          }
          final c = cards[i];
          return Dismissible(
            key: ValueKey('dismiss.${c.id}'),
            direction: DismissDirection.endToStart,
            onDismissed: (_) => _swipeAway(c),
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: BkSpacing.s24),
              decoration: BoxDecoration(
                color: BkColors.surface2,
                borderRadius: BorderRadius.circular(BkRadii.card),
              ),
              child: const Icon(Icons.delete_outline, color: BkColors.textLo),
            ),
            child: WordCard(
              key: VaultScreen.cardKey(c.id),
              card: c,
              bookTitle: titles[c.bookId],
              onTap: () => _openDetail(c),
            ),
          );
        },
      );
    }

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (saved.isNotEmpty) ...[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: TextField(
              key: VaultScreen.searchKey,
              controller: _query,
              onChanged: ref.read(vaultQueryProvider.notifier).set,
              style: BkText.body.copyWith(color: BkColors.textHi),
              cursorColor: BkColors.textHi,
              decoration: InputDecoration(
                hintText: 'Search words',
                hintStyle: BkText.body.copyWith(color: BkColors.textLo),
                prefixIcon: const Icon(Icons.search, color: BkColors.textLo),
                filled: true,
                fillColor: BkColors.surface2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(BkRadii.button),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (bookIds.length > 1 || bookFilter != null)
            SizedBox(
              height: 36 + BkSpacing.s12 * 2,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                  horizontal: gutter,
                  vertical: BkSpacing.s12,
                ),
                children: [
                  LibraryChip(
                    key: const Key('vault.chip.all'),
                    label: 'All books',
                    selected: bookFilter == null,
                    onTap: () =>
                        ref.read(vaultBookFilterProvider.notifier).set(null),
                  ),
                  for (final id in {...bookIds, ?bookFilter}) ...[
                    const SizedBox(width: BkSpacing.s8),
                    LibraryChip(
                      key: VaultScreen.bookChipKey(id),
                      label: titles[id] ?? 'Unknown book',
                      selected: bookFilter == id,
                      onTap: () => ref
                          .read(vaultBookFilterProvider.notifier)
                          .set(bookFilter == id ? null : id),
                    ),
                  ],
                ],
              ),
            )
          else
            const SizedBox(height: BkSpacing.s12),
        ],
        Expanded(child: body),
      ],
    );
    // A readable column on a wide window; the empty state centres in the whole area.
    return saved.isEmpty
        ? column
        : Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: column,
            ),
          );
  }
}

class _EmptyWords extends StatelessWidget {
  const _EmptyWords();

  @override
  Widget build(BuildContext context) => Center(
    key: const Key('vault.empty'),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const OrnamentDivider(icon: OrnamentIcon.quill),
          Text(
            'Look up a word while reading and save it here.',
            textAlign: TextAlign.center,
            style: BkText.body.copyWith(color: BkColors.textLo),
          ),
        ],
      ),
    ),
  );
}

/// The detail sheet with its live state: Open in book works off the UI isolate and reports why it could not.
class _DetailHost extends ConsumerStatefulWidget {
  const _DetailHost({required this.card, required this.bookTitle});

  final VocabCard card;
  final String? bookTitle;

  @override
  ConsumerState<_DetailHost> createState() => _DetailHostState();
}

class _DetailHostState extends ConsumerState<_DetailHost> {
  String? _message;
  var _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = 'Opening…';
    });
    final nav = Navigator.of(context);
    final message = await openCardInBook(context, ref, widget.card);
    if (!mounted) return;
    if (message == null) {
      nav.pop();
    } else {
      setState(() {
        _busy = false;
        _message = message;
      });
    }
  }

  Future<void> _remove() async {
    final nav = Navigator.of(context);
    final db = await ref.read(appDatabaseProvider.future);
    if (!mounted) return;
    // The snackbar lives in the shell below this sheet; it shows once the sheet is gone.
    deleteVocabWithUndo(
      context,
      ref,
      widget.card,
      db.vocab,
      bottomInset: ref.read(formFactorProvider) == FormFactor.phone ? 172 : 0,
    );
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final local = ref.watch(localBookIdsProvider);
    return WordDetailSheet(
      card: widget.card,
      bookTitle: widget.bookTitle,
      bookOnDevice: local.contains(widget.card.bookId),
      onOpen: _open,
      onRemove: _remove,
      message: _message,
    );
  }
}
