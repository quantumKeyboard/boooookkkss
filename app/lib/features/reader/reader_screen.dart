import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'reader_controller.dart';
import 'reader_providers.dart';
import 'reader_style.dart';
import 'scroll_reader_view.dart';
import 'supported_formats.dart';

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
    final reader = ref.watch(readerControllerProvider(bookId));
    final theme = reader.value?.prefs.theme ?? ReaderThemes.defaultTheme;
    return Scaffold(
      backgroundColor: theme.background,
      body: switch (reader) {
        AsyncData(:final value) => ReaderBody(bookId: bookId, state: value),
        AsyncError(:final error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(BkSpacing.s24),
            child: Text(
              error is UnsupportedFormatException
                  ? '${error.format.name.toUpperCase()} books are not supported.'
                  : 'This book could not be opened.\n$error',
              textAlign: TextAlign.center,
              style: BkText.body.copyWith(color: theme.text),
            ),
          ),
        ),
        _ => const SizedBox.expand(),
      },
    );
  }
}

/// The open book: reports the viewport to the controller and shows the current reading mode.
class ReaderBody extends ConsumerWidget {
  const ReaderBody({super.key, required this.bookId, required this.state});

  final String bookId;
  final ReaderState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(readerControllerProvider(bookId).notifier);
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          if (state.layout?.viewport != size) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => controller.setViewport(size),
            );
          }
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapUp: (d) {
              final third = size.width / 3;
              if (d.localPosition.dx > third &&
                  d.localPosition.dx < 2 * third) {
                controller.toggleChrome();
              }
            },
            child: state.layout == null
                ? const SizedBox.expand()
                : ScrollReaderView(bookId: bookId, state: state),
          );
        },
      ),
    );
  }
}
