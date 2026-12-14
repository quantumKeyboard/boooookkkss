import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import 'library_providers.dart';

/// The cover file of a book, keyed by `Book.coverPath` (null → no image). Memory is kept small by decoding at
/// most 300 px wide.
final coverImageProvider = Provider.family<ImageProvider?, String?>((
  ref,
  coverPath,
) {
  if (coverPath == null) return null;
  final dir = ref.watch(coversDirProvider).value;
  if (dir == null) return null;
  return ResizeImage.resizeIfNeeded(
    300,
    null,
    FileImage(File('$dir/$coverPath')),
  );
});

/// One cover in the grid: the picture, ribbon and % when in progress; dimmed with a cloud when the file is not
/// on this device.
class LibraryCover extends ConsumerWidget {
  const LibraryCover({
    super.key,
    required this.entry,
    required this.onOpen,
    this.lifted = false,
  });

  final LibraryEntry entry;
  final VoidCallback onOpen;

  /// The pull-out lift (T411).
  final bool lifted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = entry.book;
    final cloud = entry.presence != BookPresence.local;
    final card = CoverCard(
      title: book.title ?? 'Untitled',
      author: book.author,
      image: ref.watch(coverImageProvider(book.coverPath)),
      progress: entry.percent,
      lifted: lifted,
      onTap: onOpen,
    );
    if (!cloud) return card;
    return Stack(
      children: [
        Opacity(opacity: 0.45, child: card),
        const Positioned(
          left: BkSpacing.s8,
          top: BkSpacing.s8,
          child: ExcludeSemantics(
            child: Icon(Icons.cloud_outlined, size: 20, color: BkColors.textHi),
          ),
        ),
      ],
    );
  }
}
