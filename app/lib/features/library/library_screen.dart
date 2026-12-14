import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart'
    show Icons, PopupMenuButton, PopupMenuItem, showModalBottomSheet;

import '../../shell/destinations.dart';
import '../../shell/form_factor.dart';
import '../detail/book_detail_screen.dart';
import 'library_cover.dart';
import 'library_providers.dart';
import 'library_sections.dart';

/// The Library (VISUAL_SPEC §5.2): Currently Reading first, then a section per shelf.
class LibraryScreen extends ConsumerWidget {
  const LibraryScreen({super.key});

  static const addFolderKey = Key('library.addFolder');
  static const addBooksKey = Key('library.addBooks');
  static const menuKey = Key('library.menu');
  static const clearFilterKey = Key('library.clearFilter');

  /// The cover of [bookId] in the grid.
  static Key coverKey(String bookId) => Key('library.cover.$bookId');

  /// The heading of section [id].
  static Key sectionKey(String id) => Key('library.section.$id');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(formFactorProvider) == FormFactor.phone;
    final entriesAsync = ref.watch(libraryEntriesProvider);
    final shelves = ref.watch(shelvesProvider);
    final filter = ref.watch(libraryFilterProvider);
    final status = ref.watch(scanStatusProvider).value;
    final opening = ref.watch(openingCoverProvider);
    final entries = entriesAsync.value ?? const <LibraryEntry>[];
    final sections = buildSections(
      entries: entries,
      shelves: shelves,
      filter: filter,
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    final gutter = phone ? BkSpacing.phoneGutter : 0.0;

    Widget body;
    if (entriesAsync.isLoading && entries.isEmpty) {
      body = const SizedBox.expand();
    } else if (entries.isEmpty) {
      body = const _EmptyLibrary();
    } else if (sections.isEmpty) {
      body = const _NothingHere();
    } else {
      body = LayoutBuilder(
        builder: (context, box) {
          final columns = phone
              ? 2
              : math.max(2, ((box.maxWidth + 16) / (180 + 16)).floor());
          final cellWidth =
              (box.maxWidth - 2 * gutter - 16.0 * (columns - 1)) / columns;
          // 2:3 cover + 8 gap + the % line
          final cellHeight = cellWidth * 1.5 + 32;
          return CustomScrollView(
            slivers: [
              for (final section in sections) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    key: LibraryScreen.sectionKey(section.id),
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    child: SectionCaps.section(
                      section.title,
                      count: '${section.entries.length}',
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: gutter),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 24,
                      mainAxisExtent: cellHeight,
                    ),
                    itemCount: section.entries.length,
                    itemBuilder: (context, i) {
                      final entry = section.entries[i];
                      return Align(
                        alignment: Alignment.topCenter,
                        child: LibraryCover(
                          key: LibraryScreen.coverKey(entry.book.id),
                          entry: entry,
                          heroTag: opening == '${section.id}|${entry.book.id}'
                              ? coverHeroTag(entry.book.id)
                              : null,
                          onOpen: () => _open(context, ref, section.id, entry),
                        ),
                      );
                    },
                  ),
                ),
              ],
              SliverToBoxAdapter(child: SizedBox(height: bottom + 24)),
            ],
          );
        },
      );
    }

    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TopBar(phone: phone, gutter: gutter),
          if (status != null)
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, BkSpacing.s8),
              child: Text(
                status,
                style: BkText.bodySmall.copyWith(color: BkColors.textLo),
              ),
            ),
          if (!filter.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: _FilterChips(filter: filter, shelves: shelves),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }

  /// A tap opens the detail screen (which says "Not on this device" for a cloud-only book).
  void _open(
    BuildContext context,
    WidgetRef ref,
    String sectionId,
    LibraryEntry entry,
  ) {
    ref.read(openingCoverProvider.notifier).set(sectionId, entry.book.id);
    openBookDetail(context, entry.book.id);
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.phone, required this.gutter});

  final bool phone;
  final double gutter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Row(
          children: [
            if (phone)
              ExcludeSemantics(
                child: SizedBox(
                  width: 28,
                  height: 38,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.asset(
                      'assets/brand/logo x2.png',
                      fit: BoxFit.cover,
                      cacheWidth: 84,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              )
            else
              Text(
                'LIBRARY',
                style: BkText.display.copyWith(color: BkColors.textHi),
              ),
            const Spacer(),
            DecoratedBox(
              decoration: BoxDecoration(
                color: BkColors.surface2,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MenuButton(
                    buttonKey: LibraryScreen.menuKey,
                    icon: Icons.more_horiz,
                    label: 'More',
                    items: const [
                      ('rescan', 'Rescan library'),
                      ('folders', 'Folders…'),
                      ('settings', 'Settings'),
                    ],
                    onSelected: (v) => _more(context, ref, v),
                  ),
                  _MenuButton(
                    buttonKey: LibraryScreen.addFolderKey,
                    icon: Icons.add,
                    label: 'Add',
                    items: const [('folder', 'Add folder')],
                    onSelected: (_) =>
                        ref.read(libraryActionsProvider).addFolder(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _more(BuildContext context, WidgetRef ref, String value) {
    switch (value) {
      case 'rescan':
        ref.read(libraryActionsProvider).rescanAll();
      case 'folders':
        showFoldersSheet(context, ref);
      case 'settings':
        context.go(AppRoutes.settings);
    }
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.items,
    required this.onSelected,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final List<(String, String)> items;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      key: buttonKey,
      tooltip: label,
      color: BkColors.surface2,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final (value, text) in items)
          PopupMenuItem<String>(
            value: value,
            child: Text(
              text,
              style: BkText.body.copyWith(color: BkColors.textHi),
            ),
          ),
      ],
      child: SizedBox(
        width: 40,
        height: 40,
        child: Icon(icon, size: 22, color: BkColors.textHi),
      ),
    );
  }
}

class _FilterChips extends ConsumerWidget {
  const _FilterChips({required this.filter, required this.shelves});

  final LibraryFilterState filter;
  final List<ShelfView> shelves;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labels = <String>[
      if (filter.shelfId != null)
        shelves.where((s) => s.id == filter.shelfId).firstOrNull?.title ??
            'Shelf',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: BkSpacing.s8),
      child: Pressable(
        key: LibraryScreen.clearFilterKey,
        onPressed: ref.read(libraryFilterProvider.notifier).clear,
        semanticLabel: 'Clear filter',
        minSize: const Size(0, 36),
        builder: (context, s) => Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s12),
          decoration: BoxDecoration(
            color: BkColors.tealDeep,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                labels.join(' · '),
                style: BkText.bodySmall.copyWith(color: BkColors.tealLight),
              ),
              const SizedBox(width: BkSpacing.s8),
              const Icon(Icons.close, size: 16, color: BkColors.tealLight),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyLibrary extends ConsumerWidget {
  const _EmptyLibrary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: SizedBox(
              width: 96 * 28 / 38,
              height: 96,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/brand/logo x2.png',
                  fit: BoxFit.cover,
                  cacheWidth: 200,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: BkSpacing.s20),
          Text(
            'NO BOOKS YET',
            style: BkText.display.copyWith(color: BkColors.textHi),
          ),
          const SizedBox(height: BkSpacing.s8),
          Text(
            'Add a folder and its books appear as shelves.',
            textAlign: TextAlign.center,
            style: BkText.bodySmall.copyWith(color: BkColors.textLo),
          ),
          const SizedBox(height: BkSpacing.s20),
          Align(
            heightFactor: 1,
            widthFactor: 1,
            child: Pressable(
              key: LibraryScreen.addBooksKey,
              onPressed: ref.read(libraryActionsProvider).addFolder,
              semanticLabel: 'Add books',
              minSize: const Size(0, 48),
              builder: (context, s) => Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s24),
                decoration: BoxDecoration(
                  color: s.pressed ? BkColors.tealDeep : BkColors.teal,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    'Add books',
                    style: BkText.body.copyWith(
                      color: BkColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NothingHere extends StatelessWidget {
  const _NothingHere();

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      'Nothing here.',
      style: BkText.body.copyWith(color: BkColors.textLo),
    ),
  );
}

/// The list of watched folders, each removable (Library `…` → Folders…).
Future<void> showFoldersSheet(BuildContext context, WidgetRef ref) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BkColors.surface.withValues(alpha: 0),
      barrierColor: BottomSheetSurface.scrim,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (context) => BottomSheetSurface(child: _FoldersSheet(ref: ref)),
    );

class _FoldersSheet extends ConsumerWidget {
  const _FoldersSheet({required this.ref});

  final WidgetRef ref;

  @override
  Widget build(BuildContext context, WidgetRef _) {
    final roots = ref.watch(watchedRootsProvider).value ?? const [];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionCaps('Folders'),
        const SizedBox(height: BkSpacing.s12),
        if (roots.isEmpty)
          Text(
            'No folders yet.',
            style: BkText.bodySmall.copyWith(color: BkColors.textLo),
          ),
        for (final root in roots)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: BkSpacing.s8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        root.displayName,
                        style: BkText.body.copyWith(color: BkColors.textHi),
                      ),
                      Text(
                        root.kind == RootKind.saf
                            ? 'Android folder'
                            : root.path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: BkText.bodySmall.copyWith(
                          color: BkColors.textLo,
                        ),
                      ),
                    ],
                  ),
                ),
                Pressable(
                  onPressed: () =>
                      ref.read(libraryActionsProvider).removeRoot(root),
                  semanticLabel: 'Remove ${root.displayName}',
                  builder: (context, s) => const Icon(
                    Icons.delete_outline,
                    size: 22,
                    color: BkColors.textLo,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
