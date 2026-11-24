import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/motion.dart';
import '../utils/deck_card_motion.dart';

/// A card follows the drag signal without rebuilding its note content.
class AnimatedDeckCard extends StatelessWidget {
  const AnimatedDeckCard({
    super.key,
    required this.role,
    required this.dateKey,
    required this.drag,
    required this.cardSize,
    required this.stageSize,
    required this.topReveal,
    required this.bottomReveal,
    required this.child,
    this.hideRestingPreviews = false,
  });

  final DeckCardRole role;
  final String dateKey;
  final ValueListenable<Offset> drag;
  final Size cardSize;
  final Size stageSize;
  final double topReveal;
  final double bottomReveal;
  final Widget child;
  final bool hideRestingPreviews;

  @override
  Widget build(BuildContext context) {
    final bool current = role == DeckCardRole.current;
    final bool reduced = reduceMotion(context);
    return ValueListenableBuilder<Offset>(
      valueListenable: drag,
      child: RepaintBoundary(child: child),
      builder: (context, offset, card) {
        if (!current && hideRestingPreviews && offset == Offset.zero) {
          return const SizedBox.shrink();
        }
        final DeckCardMotion motion = DeckCardMotion.forCard(
          role: role,
          drag: offset,
          cardSize: cardSize,
        );
        final double extraHeight = motion.offset.dy < 0
            ? topReveal
            : offset.dy != 0
            ? bottomReveal
            : 0;
        // A fully off-screen preview does not build its note list or photos.
        if (!current &&
            (motion.offset.dx.abs() >=
                    (stageSize.width + cardSize.width * motion.scale) / 2 +
                        motion.blur ||
                motion.offset.dy.abs() >=
                    (stageSize.height + cardSize.height * motion.scale) / 2 +
                        motion.blur +
                        extraHeight)) {
          return const SizedBox.shrink();
        }
        final double rotationX = reduced ? 0 : motion.rotateX * math.pi / 180;
        final double rotationY = reduced ? 0 : motion.rotateY * math.pi / 180;
        final Matrix4 matrix = Matrix4.identity()
          ..setEntry(
            3,
            2,
            0.001,
          ) // 3D perspektif derinliği (Apple Cover Flow derinlik hissi)
          ..scaleByDouble(motion.scale, motion.scale, 1.0, 1.0)
          ..rotateX(rotationX)
          ..rotateY(rotationY);
        final double blur = reduced ? 0 : motion.blur;
        Widget rendered = Transform(
          alignment: Alignment.center,
          transformHitTests: false,
          transform: matrix,
          child: card,
        );
        if (!current) {
          rendered = Opacity(
            key: Key('deck_card_opacity_$dateKey'),
            opacity: motion.opacity,
            child: ImageFiltered(
              enabled: blur > .1,
              imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: rendered,
            ),
          );
        }
        return IgnorePointer(
          ignoring: !current,
          child: ExcludeSemantics(
            excluding: !current,
            child: Transform.translate(
              key: Key('deck_card_offset_$dateKey'),
              transformHitTests: false,
              offset: motion.offset,
              child: rendered,
            ),
          ),
        );
      },
    );
  }
}
