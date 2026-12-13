import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../typography.dart';
import 'pressable.dart';
import 'ribbon.dart';

/// A book cover for grids: aspect 2 : 3, radius 8, soft shadow. An in-progress book ([progress] in
/// (0, 1)) carries the [Ribbon] and a `%` line under the cover. No title text is drawn on a cover that
/// has an [image]; without one, a tile with the [title] and [author] stands in. [lifted] raises the
/// cover 10 dp with the stronger shadow (the Library pull-out, DESIGN §4.2).
class CoverCard extends StatelessWidget {
  const CoverCard({
    super.key,
    required this.title,
    this.author,
    this.image,
    this.progress,
    this.lifted = false,
    this.onTap,
  });

  final String title;
  final String? author;

  /// The cover picture, or null for the fallback tile.
  final ImageProvider? image;

  /// 0–1, or null when the book has not been started. 0 and 1 count as not in progress.
  final double? progress;

  final bool lifted;
  final VoidCallback? onTap;

  bool get _inProgress => progress != null && progress! > 0 && progress! < 1;

  @override
  Widget build(BuildContext context) {
    final cover = AspectRatio(
      aspectRatio: 2 / 3,
      child: AnimatedContainer(
        duration: motionDuration(context, BkMotion.base),
        curve: BkMotion.curve,
        transform: Matrix4.translationValues(0, lifted ? -10 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(BkRadii.cover),
          boxShadow: [lifted ? BkShadows.coverLift : BkShadows.cover],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(BkRadii.cover),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (image != null)
                Image(
                  image: image!,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                )
              else
                _FallbackTile(title: title, author: author),
              if (_inProgress)
                const Positioned(top: 0, right: 10, child: Ribbon()),
            ],
          ),
        ),
      ),
    );

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        cover,
        if (_inProgress) ...[
          const SizedBox(height: BkSpacing.s8),
          Text(
            '${(progress! * 100).round()}%',
            style: BkText.label.copyWith(color: BkColors.textLo),
          ),
        ],
      ],
    );

    final label = [
      title,
      ?author,
      if (_inProgress) '${(progress! * 100).round()} percent read',
    ].join(', ');
    if (onTap == null) {
      return Semantics(
        label: label,
        child: ExcludeSemantics(child: body),
      );
    }
    return Pressable(
      onPressed: onTap,
      semanticLabel: label,
      minSize: Size.zero,
      builder: (context, s) => AnimatedScale(
        scale: s.pressed ? 0.98 : 1,
        duration: motionDuration(context, BkMotion.fast),
        child: ExcludeSemantics(child: body),
      ),
    );
  }
}

class _FallbackTile extends StatelessWidget {
  const _FallbackTile({required this.title, this.author});

  final String title;
  final String? author;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: BkColors.surface2,
        border: Border.all(color: BkColors.line),
        borderRadius: BorderRadius.circular(BkRadii.cover),
      ),
      child: Padding(
        padding: const EdgeInsets.all(BkSpacing.s12),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: BkText.pillTitle.copyWith(color: BkColors.textHi),
              ),
              if (author != null) ...[
                const SizedBox(height: BkSpacing.s8),
                Text(
                  author!,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
