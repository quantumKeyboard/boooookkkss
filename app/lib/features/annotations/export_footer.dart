import 'dart:async';

import 'package:data/data.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'annotation_providers.dart';
import 'auto_sync.dart';
import 'export_target.dart';
import '../reader/reader_providers.dart';

/// The Notes & highlights sheet's export row: **Export…** writes this book's Markdown file into the export folder (asked
/// for the first time), **Change folder** picks another. The outcome shows once under it; failures are never thrown.
class ExportFooter extends ConsumerStatefulWidget {
  const ExportFooter({super.key, required this.bookId, required this.theme});

  final String bookId;
  final ReaderTheme theme;

  @override
  ConsumerState<ExportFooter> createState() => _ExportFooterState();
}

class _ExportFooterState extends ConsumerState<ExportFooter> {
  ExportTarget? _target;
  String? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.read(exportFolderProvider.future).then((f) => f.current()).then((t) {
      if (mounted && _target == null) setState(() => _target = t);
    }, onError: (Object _) {});
  }

  Future<void> _export({bool pick = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final folder = await ref.read(exportFolderProvider.future);
      final target = pick
          ? await folder.pick()
          : (_target ?? await folder.pick());
      if (target == null) return;
      if (mounted) setState(() => _target = target);
      final exporter = await ref.read(annotationExporterProvider.future);
      final name = await exporter.exportBook(widget.bookId, target);
      if (mounted) setState(() => _status = 'Exported $name');
    } on Object catch (e) {
      if (mounted) setState(() => _status = 'Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Turning auto-sync on needs a folder (asked for when none) and writes this book once at once.
  Future<void> _setAutoSync(bool on) async {
    final db = await ref.read(appDatabaseProvider.future);
    if (on && _target == null) {
      final folder = await ref.read(exportFolderProvider.future);
      final target = await folder.pick();
      if (target == null) return;
      if (mounted) setState(() => _target = target);
    }
    await db.settings.put(
      SettingsKeys.annotationsAutoSync,
      on ? 'true' : 'false',
    );
    if (on) await _export();
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final autoSync = ref.watch(autoSyncEnabledProvider).value ?? false;
    final error = ref.watch(autoSyncErrorProvider);
    if (error != null) {
      // Shown once: the status line takes it, the provider forgets it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(autoSyncErrorProvider.notifier).set(null);
        setState(() => _status = error);
      });
    }
    final label = BkText.label.copyWith(color: theme.text);
    final dim = BkText.label.copyWith(color: theme.dim);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Link(
              key: const Key('export.run'),
              text: _busy ? 'Exporting…' : 'Export…',
              style: label,
              onTap: _export,
            ),
            const SizedBox(width: BkSpacing.s12),
            Expanded(
              child: Text(
                _target?.label ?? 'No folder yet',
                key: const Key('export.folder'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dim,
              ),
            ),
            if (_target != null)
              _Link(
                key: const Key('export.change'),
                text: 'Change folder',
                style: dim,
                onTap: () => _export(pick: true),
              ),
          ],
        ),
        Semantics(
          toggled: autoSync,
          label: 'Auto-sync',
          hint: 'Rewrite the file after every change',
          excludeSemantics: true,
          child: GestureDetector(
            key: const Key('export.autoSync'),
            behavior: HitTestBehavior.opaque,
            onTap: () => unawaited(_setAutoSync(!autoSync)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: BkSpacing.s8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Auto-sync: rewrite the file after every change',
                      style: dim,
                    ),
                  ),
                  _Switch(on: autoSync, theme: theme),
                ],
              ),
            ),
          ),
        ),
        if (_status case final status?)
          Text(status, key: const Key('export.status'), style: dim),
      ],
    );
  }
}

/// A small switch in the reader theme's colours (no teal in the reader).
class _Switch extends StatelessWidget {
  const _Switch({required this.on, required this.theme});

  final bool on;
  final ReaderTheme theme;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 120),
    width: 36,
    height: 20,
    padding: const EdgeInsets.all(2),
    alignment: on ? Alignment.centerRight : Alignment.centerLeft,
    decoration: BoxDecoration(
      color: on ? theme.text : theme.text.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(color: theme.surface, shape: BoxShape.circle),
    ),
  );
}

class _Link extends StatelessWidget {
  const _Link({
    super.key,
    required this.text,
    required this.style,
    required this.onTap,
  });

  final String text;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: BkSpacing.s12),
        child: Text(text, style: style),
      ),
    ),
  );
}

/// Library › More › Export notes…: writes a file for every book with annotations into the export folder (asked for
/// the first time) and says how it went in a snack bar.
Future<void> exportAllAnnotations(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  void tell(String m) =>
      messenger?.showSnackBar(SnackBar(content: Text(m, style: BkText.body)));
  try {
    final folder = await ref.read(exportFolderProvider.future);
    final target = await folder.current() ?? await folder.pick();
    if (target == null) return;
    final exporter = await ref.read(annotationExporterProvider.future);
    final n = await exporter.exportAll(target);
    tell(
      n == 0
          ? 'No highlights or notes to export yet.'
          : 'Exported $n ${n == 1 ? 'book' : 'books'} to ${target.label}',
    );
  } on Object catch (e) {
    tell('Export failed: $e');
  }
}
