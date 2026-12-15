import 'dart:io';
import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../common/confirm_sheet.dart';
import '../common/undo_snackbar.dart';
import '../reader/reader_providers.dart';

import 'package:domain/domain.dart';

/// Deletes the file at a path (the app's private copy of a picked book), off the UI isolate. Replaceable in tests.
final appCopyDeleterProvider = Provider<Future<void> Function(String path)>(
  (ref) =>
      (path) => Isolate.run(() {
        try {
          File(path).deleteSync();
        } on FileSystemException {
          // Already gone.
        }
      }),
);

/// Where the app keeps copies of books picked on Android (`<appSupport>/books`): the only files it may delete.
final appBooksDirProvider = FutureProvider<String>(
  (ref) async => '${await ref.watch(appSupportDirProvider.future)}/books',
);

/// True when [path] is inside [booksDir] (separators normalised).
bool isAppCopy(String path, String booksDir) {
  String norm(String p) => p.replaceAll(r'\', '/');
  return norm(path).startsWith('${norm(booksDir)}/');
}

/// Removes [entry]'s book from the library (T728): asks first (the file stays; an unchecked option also deletes its
/// highlights, notes and reading history), then hides the book at once and removes it when the undo window ends.
/// Returns true when the owner confirmed. Only the app's own copy of a picked book is ever deleted from disk.
Future<bool> removeBookWithUndo(
  BuildContext context,
  WidgetRef ref,
  LibraryEntry entry, {
  double bottomInset = 0,
}) async {
  final db = await ref.read(appDatabaseProvider.future);
  final path = await db.books.localPath(entry.book.id);
  final booksDir = await ref.read(appBooksDirProvider.future);
  if (!context.mounted) return false;
  final copy = path != null && isAppCopy(path, booksDir);
  final title = entry.book.title ?? 'this book';
  final answer = await showConfirmSheet(
    context,
    title: 'Remove "$title" from your library?',
    body:
        'Your file stays where it is. Your highlights, notes, vocabulary '
        'and reading history are kept.'
        '${copy ? " This also deletes the app's private copy of the file." : ""}',
    confirmLabel: 'Remove',
    optionLabel: 'Also delete its highlights, notes and reading history',
  );
  if (answer == null || !context.mounted) return false;
  final deleter = ref.read(appCopyDeleterProvider);
  deleteWithUndo(
    context,
    ref,
    id: entry.book.id,
    message: '"$title" removed',
    bottomInset: bottomInset,
    commit: () async {
      await db.books.remove(entry.book.id, alsoNotes: answer.option);
      if (copy) await deleter(path);
    },
  );
  return true;
}
