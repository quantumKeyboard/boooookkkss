import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'reader_providers.dart';

/// The reader's route: full screen, outside the shell.
const readerRoutePattern = '/read/:bookId';
String readerRoute(String bookId) => '/read/$bookId';

/// Opens the reader on [bookId].
void openReader(BuildContext context, String bookId) =>
    context.push(readerRoute(bookId));

/// A book opened for reading: its record and its engine document (closed when no longer watched).
final class OpenedBook {
  const OpenedBook(this.book, this.doc);

  final Book book;
  final BookDocument doc;
}

final openedBookProvider = FutureProvider.autoDispose
    .family<OpenedBook, String>((ref, bookId) async {
      final db = await ref.watch(appDatabaseProvider.future);
      final engine = await ref.watch(readerEngineProvider.future);
      final book = await db.books.byId(bookId);
      final path = await db.books.localPath(bookId);
      if (book == null || path == null) {
        throw StateError('No book with id $bookId on this device');
      }
      final doc = await engine.open(path);
      ref.onDispose(doc.close);
      return OpenedBook(book, doc);
    });

/// The reading screen.
class ReaderScreen extends ConsumerWidget {
  const ReaderScreen({super.key, required this.bookId});

  final String bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ReaderThemes.defaultTheme;
    final opened = ref.watch(openedBookProvider(bookId));
    return Scaffold(
      backgroundColor: theme.background,
      body: SafeArea(
        child: switch (opened) {
          AsyncData(:final value) => ReaderBody(opened: value),
          AsyncError(:final error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(BkSpacing.s24),
              child: Text(
                'This book could not be opened.\n$error',
                textAlign: TextAlign.center,
                style: BkText.body.copyWith(color: theme.text),
              ),
            ),
          ),
          _ => const SizedBox.expand(),
        },
      ),
    );
  }
}

/// What the reader shows once the book is open. Replaced by the scroll and paged views (T309, T313).
class ReaderBody extends StatelessWidget {
  const ReaderBody({super.key, required this.opened});

  final OpenedBook opened;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      opened.book.title ?? 'Untitled',
      style: BkText.title.copyWith(color: ReaderThemes.defaultTheme.text),
    ),
  );
}
