import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../gradients.dart';
import '../tokens.dart';
import '../typography.dart';
import 'pressable.dart';

/// "Continue reading": the floating pill with the cover thumbnail, the book title, a caption such as
/// "Continue reading from page 22" and a round play button. 72 dp high, radius 28, `surface2`, with the
/// brand-gradient glow behind it (VISUAL_SPEC §3.7). The whole pill and the play button both call
/// [onOpen]. The shell hides it when no book is in progress; it does not hide itself.
///
/// The glow is painted outside the pill's bounds, so leave room (about 56 dp below) or do not clip it.
class ContinuePill extends StatelessWidget {
  const ContinuePill({
    super.key,
    required this.title,
    required this.caption,
    required this.onOpen,
    this.cover,
  });

  final String title;

  /// Second line, drawn in caps (`overline`).
  final String caption;

  /// The cover thumbnail, or null for a plain tile.
  final ImageProvider? cover;

  final VoidCallback onOpen;

  static const double height = 72;
  static const double _thumbWidth = 40;
  static const double _thumbHeight = 56;
  static const double _playSize = 48;

  @override
  Widget build(BuildContext context) {
    final pill = ClipRRect(
      borderRadius: BorderRadius.circular(BkRadii.pill),
      child: ColoredBox(
        color: BkColors.surface2,
        child: Padding(
          padding: const EdgeInsets.all(BkSpacing.s8),
          child: Row(
            children: [
              _Thumb(image: cover),
              const SizedBox(width: BkSpacing.s12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BkText.pillTitle.copyWith(color: BkColors.textHi),
                    ),
                    Text(
                      caption.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BkText.overline.copyWith(color: BkColors.textLo),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: BkSpacing.s12),
              _PlayButton(onPressed: onOpen),
            ],
          ),
        ),
      ),
    );

    return SizedBox(
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(child: IgnorePointer(child: _Glow())),
          ),
          Positioned.fill(
            child: Pressable(
              onPressed: onOpen,
              semanticLabel: '$title. $caption',
              minSize: Size.zero,
              builder: (context, s) => AnimatedScale(
                scale: s.pressed ? 0.98 : 1,
                duration: motionDuration(context, BkMotion.fast),
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(BkRadii.pill),
                    color: s.pressed
                        ? BkColors.textHi.withValues(alpha: 0.08)
                        : null,
                    border: s.focused
                        ? Border.all(
                            color: BkColors.tealLight,
                            width: BkSizes.focusRing,
                          )
                        : null,
                  ),
                  child: ExcludeSemantics(child: pill),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: BkShadows.pillGlowOffset,
      child: ImageFiltered(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: BkShadows.pillGlowSigma,
          sigmaY: BkShadows.pillGlowSigma,
          tileMode: TileMode.decal,
        ),
        child: Opacity(
          opacity: BkShadows.pillGlowAlpha,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: BkGradients.brand,
              borderRadius: BorderRadius.circular(BkRadii.pill),
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.image});

  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: ContinuePill._thumbWidth,
        height: ContinuePill._thumbHeight,
        child: image == null
            ? const ColoredBox(color: BkColors.tealDeep)
            : Image(
                image: image!,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: 'Continue reading',
      builder: (context, s) => Container(
        width: ContinuePill._playSize,
        height: ContinuePill._playSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: BkColors.teal,
          border: s.focused
              ? Border.all(color: BkColors.tealLight, width: BkSizes.focusRing)
              : null,
        ),
        foregroundDecoration: s.pressed
            ? BoxDecoration(
                shape: BoxShape.circle,
                color: BkColors.ink.withValues(alpha: 0.16),
              )
            : null,
        child: const Icon(
          Icons.play_arrow_rounded,
          size: 24,
          color: BkColors.ink,
        ),
      ),
    );
  }
}
