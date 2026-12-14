import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import 'library_providers.dart';
import 'pull_out_cover.dart';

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

/// One cover in the grid, with the pull-out (hover / hold lifts it, T411): the picture, ribbon and % when in progress; dimmed with a cloud when the file is not
/// on this device.
class LibraryCover extends ConsumerWidget {
  const LibraryCover({
    super.key,
    required this.entry,
    required this.onOpen,
    this.onMenu,
    this.heroTag,
  });

  final LibraryEntry entry;
  final VoidCallback onOpen;

  /// A right click on the cover (the menus arrive in T413).
  final VoidCallback? onMenu;

  /// Makes the cover the source of a Hero flight (the one being opened; the same book can show in two
  /// sections, so only one cover may carry the tag).
  final Object? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = entry.book;
    final cloud = entry.presence != BookPresence.local;
    Widget card(bool lifted) {
      final cover = CoverCard(
        title: book.title ?? 'Untitled',
        author: book.author,
        image: ref.watch(coverImageProvider(book.coverPath)),
        progress: entry.percent,
        lifted: lifted,
      );
      if (!cloud) return cover;
      return Stack(
        children: [
          Opacity(opacity: 0.45, child: cover),
          const Positioned(
            left: BkSpacing.s8,
            top: BkSpacing.s8,
            child: ExcludeSemantics(
              child: Icon(
                Icons.cloud_outlined,
                size: 20,
                color: BkColors.textHi,
              ),
            ),
          ),
        ],
      );
    }

    return PullOutCover(
      onOpen: onOpen,
      onMenu: onMenu,
      builder: (context, lifted) => heroTag == null
          ? card(lifted)
          : Hero(
              tag: heroTag!,
              // The grid cover has a % line the detail's cover does not: fly the detail's picture.
              flightShuttleBuilder: (context, animation, direction, from, to) {
                final detail =
                    (direction == HeroFlightDirection.push ? to : from).widget
                        as Hero;
                return Align(
                  alignment: Alignment.topCenter,
                  child: AspectRatio(aspectRatio: 2 / 3, child: detail.child),
                );
              },
              child: card(lifted),
            ),
    );
  }
}
