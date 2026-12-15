import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/reader_controller.dart';
import '../reader/reader_screen.dart';
import '../reader/toc_sheet.dart';
import '../common/undo_banner.dart';
import '../reader/reader_providers.dart' show appDatabaseProvider;
import 'annotation_delete.dart';
import 'annotation_providers.dart';
import 'annotations_sheet.dart';
import 'export_footer.dart';

/// The book's annotations from outside the reader (book detail): a pick opens the reader there.
Future<void> showBookAnnotations(
  BuildContext context,
  String bookId, {
  AnnotationFilter filter = AnnotationFilter.all,
}) async {
  final picked = await showReaderSheet<Annotation>(
    context,
    chromeSheetTheme,
    Consumer(
      builder: (context, ref, _) {
        final outline = ref.watch(bookOutlineProvider(bookId)).value;
        return AnnotationsSheet(
          theme: chromeSheetTheme,
          annotations:
              ref.watch(bookAnnotationsProvider(bookId)).value ?? const [],
          outline: outline?.outline ?? const [],
          fixedLayout: outline?.fixedLayout ?? false,
          initialFilter: filter,
          onSelected: (a) => Navigator.of(context).pop(a),
          onDelete: (a) => deleteAnnotationWithUndo(
            context,
            ref,
            a,
            ref.read(appDatabaseProvider).requireValue.annotations,
            snack: false,
          ),
          onDeleteAll: () => unawaited(
            deleteAllAnnotations(
              context,
              ref.read(appDatabaseProvider).requireValue.annotations,
              bookId,
            ),
          ),
          undoBanner: const UndoBanner(
            text: BkColors.textHi,
            dim: BkColors.textLo,
          ),
          footer: ExportFooter(bookId: bookId, theme: chromeSheetTheme),
        );
      },
    ),
  );
  if (picked == null || !context.mounted) return;
  ProviderScope.containerOf(
    context,
    listen: false,
  ).read(readerStartProvider(bookId).notifier).set(picked.range.start);
  openReader(context, bookId);
}
