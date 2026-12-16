import '../stats/book_stats_screen.dart' show openBookStats;
import '../stats/sessions_sheet.dart';
import '../stats/stats_format.dart';
import '../stats/stats_providers.dart';

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show Icons, Material;

import '../../shell/destinations.dart';
import '../../shell/form_factor.dart';
import '../library/library_cover.dart';
import '../library/library_providers.dart';
import '../library/organise.dart';
import '../annotations/annotations_sheet.dart' show AnnotationFilter;
import '../annotations/book_annotations.dart';
import '../dictionary/vocab_providers.dart' show bookVocabProvider;
import '../reader/reader_screen.dart';
import '../vault/vault_providers.dart';

/// Route of the detail screen of [bookId].
String bookDetailRoute(String bookId) => '/book/$bookId';
const bookDetailRoutePattern = '/book/:bookId';

/// The Hero tag shared by the grid cover and the detail cover.
String coverHeroTag(String bookId) => 'cover:$bookId';

/// Opens the detail screen of [bookId].
void openBookDetail(BuildContext context, String bookId) =>
    context.push(bookDetailRoute(bookId));

/// One library entry by book id, or null when there is none (yet).
final bookEntryProvider = Provider.autoDispose.family<LibraryEntry?, String>((
  ref,
  bookId,
) {
  final entries = ref.watch(libraryEntriesProvider).value;
  if (entries == null) return null;
  for (final e in entries) {
    if (e.book.id == bookId) return e;
  }
  return null;
});

/// The Book detail (VISUAL_SPEC §5.3, DESIGN §4.3): a hero tinted with the cover's dominant colour, the
/// cover, title and author, and a sheet with progress, the recap placeholder and the links to later phases.
class BookDetailScreen extends ConsumerWidget {
  const BookDetailScreen({super.key, required this.bookId});

  final String bookId;

  static const continueKey = Key('detail.continue');
  static const backKey = Key('detail.back');
  static const menuKey = Key('detail.menu');
  static const notOnDeviceKey = Key('detail.notOnDevice');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(bookEntryProvider(bookId));
    final loading = ref.watch(libraryEntriesProvider).isLoading;
    // Removed from the library while open (its `…` menu): leave the page.
    ref.listen(bookEntryProvider(bookId), (prev, next) {
      if (prev != null && next == null && context.mounted) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppDestination.library.path);
        }
      }
    });
    if (entry == null) {
      return _Missing(waiting: loading);
    }
    final desktop = ref.watch(formFactorProvider) == FormFactor.desktop;
    return Material(
      color: BkColors.ink,
      child: _Detail(entry: entry, desktop: desktop),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing({required this.waiting});

  final bool waiting;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BkColors.ink,
      child: SafeArea(
        child: Stack(
          children: [
            const Positioned(left: 16, top: 8, child: _BackButton()),
            if (!waiting)
              Center(
                child: Text(
                  'This book is no longer in the library.',
                  style: BkText.body.copyWith(color: BkColors.textLo),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton();

  @override
  Widget build(BuildContext context) => RoundIconButton(
    key: BookDetailScreen.backKey,
    icon: Icons.arrow_back,
    semanticLabel: 'Back',
    onPressed: () {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppDestination.library.path);
      }
    },
  );
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.entry, required this.desktop});

  final LibraryEntry entry;
  final bool desktop;

  static const _heroHeight = 420.0;
  static const _overlap = 28.0;

  /// Half of the 64 dp Continue button: it straddles the sheet's top edge.
  static const _buttonHalf = 32.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = entry.book;
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final coverW = desktop ? 180.0 : 148.0;
    final coverH = coverW * 1.5;
    final tint = book.dominantColor == null
        ? BkColors.tealDeep
        : Color(book.dominantColor!);
    final percent = entry.percent;
    final started = percent != null && percent > 0;
    final cloud = entry.presence != BookPresence.local;
    final vocabCount = ref.watch(bookVocabProvider(book.id)).value?.length ?? 0;
    final remaining = ref.watch(bookRemainingProvider(book.id));
    final pct = ((percent ?? 0) * 100).clamp(0, 100).round();

    // The content decides the height (a long title takes two lines); the gradient reaches 28 dp below it, under
    // the sheet's rounded top.
    final hero = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: -(_overlap + _buttonHalf),
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: BkGradients.hero(tint)),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: double.infinity,
            minHeight: _heroHeight + top - _overlap - _buttonHalf,
          ),
          child: Padding(
            // The Continue button's upper half is laid out below, in the sheet's Stack (so it can be tapped);
            // 16 is the gap above it.
            padding: EdgeInsets.only(top: top + 64, bottom: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Hero(
                  tag: coverHeroTag(book.id),
                  child: SizedBox(
                    width: coverW,
                    height: coverH,
                    child: CoverCard(
                      title: book.title ?? 'Untitled',
                      author: book.author,
                      image: ref.watch(coverImageProvider(book.coverPath)),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    (book.title ?? 'Untitled').toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: (desktop ? BkText.displayXL : BkText.display)
                        .copyWith(color: BkColors.textHi),
                  ),
                ),
                if (book.author != null) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      book.author!.toUpperCase(),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BkText.pillTitle.copyWith(color: BkColors.textLo),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Positioned(left: 16, top: top + 8, child: const _BackButton()),
        Positioned(
          right: 16,
          top: top + 8,
          child: RoundIconButton(
            key: BookDetailScreen.menuKey,
            icon: Icons.more_horiz,
            semanticLabel: 'Tags and collections',
            onPressed: () => showOrganiseSheet(context, book.id),
          ),
        ),
      ],
    );

    final sheet = Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24, 40, 24, 24 + bottom),
      decoration: const BoxDecoration(
        color: BkColors.surface,
        borderRadius: BkRadii.sheetTop,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: SectionCaps('Progress')),
              Text(
                '$pct %',
                style: BkText.display.copyWith(
                  fontSize: 20,
                  color: BkColors.textHi,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GradientProgressBar(value: (percent ?? 0).toDouble()),
          const SizedBox(height: 12),
          Text(
            remaining != null
                ? remainingCaption(remaining.time, remaining.sessions)
                : started
                ? '$pct % read · Reading time appears after your first sessions'
                : 'Not started',
            style: BkText.bodySmall.copyWith(color: BkColors.textLo),
          ),
          const OrnamentDivider(icon: OrnamentIcon.spectacles),
          const SectionCaps('Where you left off'),
          const SizedBox(height: 12),
          Text(
            'No recap yet',
            style: BkText.bodySmall.copyWith(color: BkColors.textLo),
          ),
          const OrnamentDivider(icon: OrnamentIcon.openBook),
          _LinkRow(
            'Reading stats',
            key: const Key('detail.stats'),
            last: false,
            onTap: () => openBookStats(context, book.id),
          ),
          _LinkRow(
            'Reading sessions',
            key: const Key('detail.sessions'),
            last: false,
            onTap: () => unawaited(showBookSessions(context, book.id)),
          ),
          _LinkRow(
            'Notes',
            key: const Key('detail.notes'),
            last: false,
            onTap: () => unawaited(
              showBookAnnotations(
                context,
                book.id,
                filter: AnnotationFilter.notes,
              ),
            ),
          ),
          _LinkRow(
            'Highlights',
            key: const Key('detail.highlights'),
            last: false,
            onTap: () => unawaited(
              showBookAnnotations(
                context,
                book.id,
                filter: AnnotationFilter.highlights,
              ),
            ),
          ),
          _LinkRow(
            'Vocab from this book',
            key: const Key('detail.vocab'),
            last: true,
            trailing: vocabCount > 0 ? '$vocabCount' : null,
            onTap: vocabCount > 0
                ? () {
                    ref
                        .read(vaultSectionProvider.notifier)
                        .set(VaultSection.words);
                    ref.read(vaultQueryProvider.notifier).set('');
                    ref.read(vaultBookFilterProvider.notifier).set(book.id);
                    context.go(AppDestination.vault.path);
                  }
                : null,
          ),
        ],
      ),
    );

    final action = cloud
        ? Container(
            key: BookDetailScreen.notOnDeviceKey,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: BkColors.surface2,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_outlined,
                  size: 18,
                  color: BkColors.textLo,
                ),
                const SizedBox(width: 8),
                Text(
                  'Not on this device',
                  style: BkText.bodySmall.copyWith(color: BkColors.textHi),
                ),
              ],
            ),
          )
        : _ContinueButton(onPressed: () => openReader(context, book.id));

    // The button straddles the sheet's top edge, so the Stack is 32 dp taller than the sheet and the button is
    // inside its bounds: a touch on its upper half still hits it.
    final column = Column(
      children: [
        hero,
        Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: _buttonHalf),
              child: sheet,
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 2 * _buttonHalf,
              child: Center(child: action),
            ),
          ],
        ),
      ],
    );

    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: desktop ? 640 : double.infinity,
          ),
          child: column,
        ),
      ),
    );
  }
}

class _ContinueButton extends StatelessWidget {
  const _ContinueButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      key: BookDetailScreen.continueKey,
      onPressed: onPressed,
      semanticLabel: 'Continue reading',
      minSize: const Size.square(64),
      builder: (context, s) => AnimatedScale(
        scale: s.pressed ? 0.96 : 1,
        duration: motionDuration(context, BkMotion.fast),
        child: Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(
            color: BkColors.teal,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.play_arrow, size: 28, color: BkColors.ink),
        ),
      ),
    );
  }
}

/// A link row; one without [onTap] leads to a later phase's screen and is disabled until then.
class _LinkRow extends StatelessWidget {
  const _LinkRow(
    this.label, {
    super.key,
    required this.last,
    this.onTap,
    this.trailing,
  });

  final String label;

  /// A short value before the chevron (a count).
  final String? trailing;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = enabled ? BkColors.textHi : BkColors.textLo;
    return Semantics(
      enabled: enabled,
      button: enabled,
      label: label,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              border: last
                  ? null
                  : const Border(bottom: BorderSide(color: BkColors.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: BkText.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                ),
                if (trailing != null)
                  Padding(
                    padding: const EdgeInsets.only(right: BkSpacing.s8),
                    child: Text(
                      trailing!,
                      style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                    ),
                  ),
                Icon(Icons.chevron_right, size: 22, color: BkColors.textLo),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
