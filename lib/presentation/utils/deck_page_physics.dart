import 'package:flutter/widgets.dart';

import '../../core/utils/swipe_threshold.dart';

/// Uses the v120 distance threshold and settles by at most one day.
class DeckPagePhysics extends PageScrollPhysics {
  const DeckPagePhysics(this.selectedPage, {super.parent});

  final int Function() selectedPage;

  @override
  DeckPagePhysics applyTo(ScrollPhysics? ancestor) =>
      DeckPagePhysics(selectedPage, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position is! PageMetrics || position.viewportDimension <= 0) {
      return super.createBallisticSimulation(position, velocity);
    }

    final double pageWidth =
        position.viewportDimension * position.viewportFraction;
    final double origin = selectedPage() * pageWidth;
    final double displacement = position.pixels - origin;
    final double threshold = SwipeThreshold.notch.clamp(0, pageWidth / 2);
    final double target =
        (origin +
                (displacement.abs() >= threshold
                    ? displacement.sign * pageWidth
                    : 0))
            .clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target == position.pixels) return null;

    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      0,
      tolerance: toleranceFor(position),
    );
  }
}
