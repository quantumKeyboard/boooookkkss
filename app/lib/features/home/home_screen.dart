import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../dev/engine_probe_screen.dart';
import '../../shell/placeholder_screen.dart';
import '../reader/reader_providers.dart';
import '../reader/reader_screen.dart';
import '../reader/supported_formats.dart';

/// Home until Phase 4 builds it: open a book file, and the books opened recently.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  /// The dev-only link to the engine probe (not in release builds).
  static const engineProbeButtonKey = Key('home.engineProbe');
  static const openBookButtonKey = Key('home.openBook');

  /// The recent-books entry of [bookId].
  static Key recentBookKey(String bookId) => Key('home.recent.$bookId');

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  var _opening = false;

  Future<void> _openBook() async {
    final path = await ref.read(pickBookFileProvider)();
    if (path == null || !mounted) return;
    setState(() => _opening = true);
    try {
      final opener = await ref.read(bookOpenerProvider.future);
      final book = await opener.openFile(path);
      if (mounted) openReader(context, book.id);
    } on UnsupportedFormatException catch (e) {
      _tell('${e.format.name.toUpperCase()} books are not supported.');
    } catch (e) {
      _tell('This book could not be opened.');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _tell(String message) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message, style: BkText.body)));
  }

  @override
  Widget build(BuildContext context) {
    final recent = ref.watch(recentBooksProvider).value ?? const <Book>[];
    return PlaceholderScreen(
      title: 'Home',
      below: Padding(
        padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton(
              key: HomeScreen.openBookButtonKey,
              onPressed: _opening ? null : _openBook,
              child: Text(
                _opening ? 'Opening…' : 'Open a book…',
                style: BkText.title.copyWith(color: BkColors.teal),
              ),
            ),
            for (final book in recent)
              _RecentBook(
                key: HomeScreen.recentBookKey(book.id),
                book: book,
                onTap: () => openReader(context, book.id),
              ),
            if (!kReleaseMode)
              TextButton(
                key: HomeScreen.engineProbeButtonKey,
                onPressed: () => context.push(engineProbeRoute),
                child: const Text('Engine probe (dev)'),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecentBook extends StatelessWidget {
  const _RecentBook({super.key, required this.book, required this.onTap});

  final Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: BkSpacing.s12,
        vertical: BkSpacing.s8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            book.title ?? 'Untitled',
            style: BkText.title.copyWith(color: BkColors.textHi),
          ),
          if (book.author != null)
            Text(
              book.author!,
              style: BkText.bodySmall.copyWith(color: BkColors.textLo),
            ),
        ],
      ),
    ),
  );
}
