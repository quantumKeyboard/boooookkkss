import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/reader_controller.dart';
import '../reader/reader_providers.dart';
import '../reader/reader_screen.dart';
import 'vocab_locator.dart';

/// Opens the reader at the saved word of [card]. The book is opened off the UI isolate and the word looked for first:
/// where the book still has it, else where `reanchor` finds it; when it cannot be found the reader opens at the stored
/// place. Returns a message when the book cannot be opened, else null.
Future<String?> openCardInBook(
  BuildContext context,
  WidgetRef ref,
  VocabCard card,
) async {
  final bookId = card.bookId;
  final range = card.range;
  if (bookId == null || range == null) {
    return 'This word was saved without a place in a book.';
  }
  final db = await ref.read(appDatabaseProvider.future);
  final path = await db.books.localPath(bookId);
  if (path == null) return 'This book is not on this device.';
  Anchor? at;
  try {
    final engine = await ref.read(readerEngineProvider.future);
    final doc = await engine.open(path);
    try {
      at = await locateCard(doc, card);
    } finally {
      await doc.close();
    }
  } on Object catch (e) {
    return 'The book could not be opened: $e';
  }
  if (!context.mounted) return null;
  ref.read(readerStartProvider(bookId).notifier).set(at ?? range.start);
  openReader(context, bookId);
  return null;
}
