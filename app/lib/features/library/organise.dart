import 'package:data/data.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart'
    show
        Icons,
        InputDecoration,
        OutlineInputBorder,
        BorderSide,
        TextField,
        showModalBottomSheet;

import '../detail/book_detail_screen.dart';
import '../reader/reader_providers.dart';
import '../common/undo_banner.dart';
import '../common/undo_snackbar.dart';
import 'book_remove.dart';
import 'library_providers.dart';

/// Writes of collections and tags (F-LIB-06). The UI talks to this; [DbOrganiseActions] is the real one.
abstract interface class OrganiseActions {
  Future<Collection> createCollection(String name);
  Future<void> renameCollection(String id, String name);
  Future<void> deleteCollection(String id);
  Future<void> addToCollection(String collectionId, String bookId);
  Future<void> removeFromCollection(String collectionId, String bookId);
  Future<Tag> createTag(String name);
  Future<void> attachTag(String tagId, String bookId);
  Future<void> detachTag(String tagId, String bookId);
  Future<void> deleteTag(String id);
}

final class DbOrganiseActions implements OrganiseActions {
  DbOrganiseActions(this._ref);

  final Ref _ref;

  Future<AppDatabase> get _db => _ref.read(appDatabaseProvider.future);

  @override
  Future<Collection> createCollection(String name) async =>
      (await _db).collections.create(name);

  @override
  Future<void> renameCollection(String id, String name) async =>
      (await _db).collections.rename(id, name);

  @override
  Future<void> deleteCollection(String id) async =>
      (await _db).collections.delete(id);

  @override
  Future<void> addToCollection(String collectionId, String bookId) async =>
      (await _db).collections.add(collectionId, bookId);

  @override
  Future<void> removeFromCollection(String collectionId, String bookId) async =>
      (await _db).collections.remove(collectionId, bookId);

  @override
  Future<Tag> createTag(String name) async => (await _db).tags.create(name);

  @override
  Future<void> attachTag(String tagId, String bookId) async =>
      (await _db).tags.attach(tagId, bookId);

  @override
  Future<void> detachTag(String tagId, String bookId) async =>
      (await _db).tags.detach(tagId, bookId);

  @override
  Future<void> deleteTag(String id) async => (await _db).tags.delete(id);
}

final organiseActionsProvider = Provider<OrganiseActions>(
  DbOrganiseActions.new,
);

/// Stable keys for tests.
abstract final class OrganiseKeys {
  static const newCollection = Key('organise.newCollection');
  static const newTag = Key('organise.newTag');
  static const remove = Key('organise.remove');
  static Key collection(String id) => Key('organise.collection.$id');
  static Key tag(String id) => Key('organise.tag.$id');
  static const manageNew = Key('collections.new');
  static Key manageRename(String id) => Key('collections.rename.$id');
  static Key manageDelete(String id) => Key('collections.delete.$id');
  static Key manageField(String id) => Key('collections.field.$id');
  static Key manageDeleteTag(String id) => Key('collections.deleteTag.$id');
}

Future<void> _sheet(BuildContext context, Widget child) =>
    showModalBottomSheet<void>(
      context: context,
      // Above the shell: its pill and tab bar must not cover the sheet.
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: BkColors.surface.withValues(alpha: 0),
      barrierColor: BottomSheetSurface.scrim,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      builder: (context) => BottomSheetSurface(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SingleChildScrollView(child: child),
        ),
      ),
    );

/// The sheet for one book: its collections and its tags, each a toggle, and a field for a new one.
Future<void> showOrganiseSheet(
  BuildContext context,
  String bookId, {
  double snackInset = 0,
}) => _sheet(context, _OrganiseSheet(bookId: bookId, snackInset: snackInset));

/// The sheet that manages collections: create, rename, delete.
Future<void> showCollectionsSheet(BuildContext context) =>
    _sheet(context, const _CollectionsSheet());

class _OrganiseSheet extends ConsumerWidget {
  const _OrganiseSheet({required this.bookId, required this.snackInset});

  final String bookId;

  /// Lifts the undo snackbar above the shell's tab bar and pill.
  final double snackInset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(bookEntryProvider(bookId));
    final collections = ref.watch(collectionsProvider).value ?? const [];
    final tags = ref.watch(tagsProvider).value ?? const [];
    final actions = ref.read(organiseActionsProvider);
    final inCollections = entry?.collectionIds ?? const <String>{};
    final withTags = entry?.tagIds ?? const <String>{};
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          (entry?.book.title ?? 'Book').toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: BkText.pillTitle.copyWith(color: BkColors.textLo),
        ),
        const SectionCaps.section('Collections'),
        for (final c in collections)
          _CheckRow(
            key: OrganiseKeys.collection(c.id),
            label: c.name,
            checked: inCollections.contains(c.id),
            onTap: () => inCollections.contains(c.id)
                ? actions.removeFromCollection(c.id, bookId)
                : actions.addToCollection(c.id, bookId),
          ),
        const SizedBox(height: BkSpacing.s8),
        _NameField(
          key: OrganiseKeys.newCollection,
          hint: 'New collection',
          onSubmit: (name) async {
            final c = await actions.createCollection(name);
            await actions.addToCollection(c.id, bookId);
          },
        ),
        const SectionCaps.section('Tags'),
        Wrap(
          spacing: BkSpacing.s8,
          runSpacing: BkSpacing.s8,
          children: [
            for (final t in tags)
              _Chip(
                key: OrganiseKeys.tag(t.id),
                label: t.name,
                selected: withTags.contains(t.id),
                onTap: () => withTags.contains(t.id)
                    ? actions.detachTag(t.id, bookId)
                    : actions.attachTag(t.id, bookId),
              ),
          ],
        ),
        const SizedBox(height: BkSpacing.s12),
        _NameField(
          key: OrganiseKeys.newTag,
          hint: 'New tag',
          onSubmit: (name) async {
            final t = await actions.createTag(name);
            await actions.attachTag(t.id, bookId);
          },
        ),
        if (entry != null) ...[
          const SizedBox(height: BkSpacing.s12),
          Pressable(
            key: OrganiseKeys.remove,
            onPressed: () async {
              final removed = await removeBookWithUndo(
                context,
                ref,
                entry,
                bottomInset: snackInset,
              );
              if (removed && context.mounted) Navigator.of(context).pop();
            },
            semanticLabel: 'Remove from library',
            minSize: const Size(0, 48),
            builder: (context, s) => SizedBox(
              height: 48,
              child: Row(
                children: [
                  const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: BkColors.textLo,
                  ),
                  const SizedBox(width: BkSpacing.s12),
                  Text(
                    'Remove from library',
                    style: BkText.body.copyWith(color: BkColors.textLo),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CollectionsSheet extends ConsumerStatefulWidget {
  const _CollectionsSheet();

  @override
  ConsumerState<_CollectionsSheet> createState() => _CollectionsSheetState();
}

class _CollectionsSheetState extends ConsumerState<_CollectionsSheet> {
  String? _editing;

  @override
  Widget build(BuildContext context) {
    final collections = ref.watch(collectionsProvider).value ?? const [];
    final tags = ref.watch(tagsProvider).value ?? const [];
    final actions = ref.read(organiseActionsProvider);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionCaps('Collections'),
        const SizedBox(height: BkSpacing.s12),
        if (collections.isEmpty)
          Text(
            'No collections yet.',
            style: BkText.bodySmall.copyWith(color: BkColors.textLo),
          ),
        for (final c in collections)
          SizedBox(
            height: 56,
            child: Row(
              children: [
                Expanded(
                  child: _editing == c.id
                      ? _NameField(
                          key: OrganiseKeys.manageField(c.id),
                          hint: 'Name',
                          initial: c.name,
                          onSubmit: (name) async {
                            await actions.renameCollection(c.id, name);
                            if (mounted) setState(() => _editing = null);
                          },
                        )
                      : Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BkText.body.copyWith(color: BkColors.textHi),
                        ),
                ),
                Pressable(
                  key: OrganiseKeys.manageRename(c.id),
                  onPressed: () =>
                      setState(() => _editing = _editing == c.id ? null : c.id),
                  semanticLabel: 'Rename ${c.name}',
                  builder: (context, s) => const Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: BkColors.textLo,
                  ),
                ),
                Pressable(
                  key: OrganiseKeys.manageDelete(c.id),
                  onPressed: () {
                    final filter = ref.read(libraryFilterProvider);
                    if (filter.collectionId == c.id) {
                      ref
                          .read(libraryFilterProvider.notifier)
                          .selectCollection(null);
                    }
                    // Hidden at once, deleted when the undo window ends (T729).
                    deleteWithUndo(
                      context,
                      ref,
                      id: c.id,
                      message: 'Collection "${c.name}" deleted',
                      commit: () => actions.deleteCollection(c.id),
                      snack: false,
                    );
                  },
                  semanticLabel: 'Delete ${c.name}',
                  builder: (context, s) => const Icon(
                    Icons.delete_outline,
                    size: 22,
                    color: BkColors.textLo,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: BkSpacing.s12),
        _NameField(
          key: OrganiseKeys.manageNew,
          hint: 'New collection',
          onSubmit: (name) async {
            await actions.createCollection(name);
          },
        ),
        const SectionCaps.section('Tags'),
        if (tags.isEmpty)
          Text(
            'No tags yet.',
            style: BkText.bodySmall.copyWith(color: BkColors.textLo),
          ),
        for (final t in tags)
          SizedBox(
            height: 48,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BkText.body.copyWith(color: BkColors.textHi),
                  ),
                ),
                Pressable(
                  key: OrganiseKeys.manageDeleteTag(t.id),
                  onPressed: () {
                    final filter = ref.read(libraryFilterProvider);
                    if (filter.tagId == t.id) {
                      ref.read(libraryFilterProvider.notifier).selectTag(null);
                    }
                    deleteWithUndo(
                      context,
                      ref,
                      id: t.id,
                      message: 'Tag "${t.name}" deleted',
                      commit: () => actions.deleteTag(t.id),
                      snack: false,
                    );
                  },
                  semanticLabel: 'Delete tag ${t.name}',
                  builder: (context, s) => const Icon(
                    Icons.delete_outline,
                    size: 22,
                    color: BkColors.textLo,
                  ),
                ),
              ],
            ),
          ),
        const UndoBanner(text: BkColors.textHi, dim: BkColors.textLo),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    super.key,
    required this.label,
    required this.checked,
    required this.onTap,
  });

  final String label;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onPressed: onTap,
    semanticLabel: label,
    minSize: const Size(0, 48),
    builder: (context, s) => SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BkText.body.copyWith(color: BkColors.textHi),
            ),
          ),
          Icon(
            checked ? Icons.check_circle : Icons.circle_outlined,
            size: 22,
            color: checked ? BkColors.teal : BkColors.textLo,
          ),
        ],
      ),
    ),
  );
}

/// A filter / tag chip.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      LibraryChip(label: label, selected: selected, onTap: onTap);
}

/// A pill: `surface2` / `textLo` at rest, `tealDeep` / `tealLight` when selected. 36 dp high.
class LibraryChip extends StatelessWidget {
  const LibraryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? BkColors.tealLight : BkColors.textLo;
    return Pressable(
      onPressed: onTap,
      semanticLabel: label,
      minSize: const Size(0, 36),
      builder: (context, s) => Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s12),
        decoration: BoxDecoration(
          color: selected ? BkColors.tealDeep : BkColors.surface2,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: BkSpacing.s4),
            ],
            Text(label, style: BkText.bodySmall.copyWith(color: fg)),
          ],
        ),
      ),
    );
  }
}

/// A one-line field that submits a trimmed, non-empty name (keyboard "done" or the + button) and clears.
class _NameField extends StatefulWidget {
  const _NameField({
    super.key,
    required this.hint,
    required this.onSubmit,
    this.initial = '',
  });

  final String hint;
  final String initial;
  final Future<void> Function(String name) onSubmit;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    _controller.clear();
    await widget.onSubmit(name);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            style: BkText.body.copyWith(color: BkColors.textHi),
            cursorColor: BkColors.teal,
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: BkText.body.copyWith(color: BkColors.textLo),
              filled: true,
              fillColor: BkColors.surface2,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: BkSpacing.s8),
        Pressable(
          onPressed: _submit,
          semanticLabel: 'Save ${widget.hint}',
          builder: (context, s) =>
              const Icon(Icons.add, size: 24, color: BkColors.teal),
        ),
      ],
    );
  }
}
