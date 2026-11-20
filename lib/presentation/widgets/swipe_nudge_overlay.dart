import 'package:flutter/material.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_tokens.dart';
import '../../domain/services/swipe_nudge.dart';

/// Vite `swipe-nudge-hand-overlay` + caption'ları (z 120).
///
/// Kartın içine yerleştirilir; `IgnorePointer` sayesinde kaydırmayı engellemez.
class SwipeNudgeOverlay extends StatelessWidget {
  const SwipeNudgeOverlay({
    super.key,
    required this.progress,
    required this.tokens,
    required this.language,
  });

  final double progress;
  final ThemeTokens tokens;
  final String language;

  Color get _surface => switch (tokens.id) {
        'light' || 'blossom' => const Color(0xFFFAF7FF),
        'dim' => const Color(0xFF393142),
        'glass' => const Color(0xFFFAF2E3),
        _ => const Color(0xFF292831),
      };

  Color get _ink => switch (tokens.id) {
        'light' || 'blossom' => const Color(0xFF70549C),
        'dim' => const Color(0xFFDECBF4),
        'glass' => const Color(0xFF795829),
        _ => const Color(0xFFF1CC80),
      };

  @override
  Widget build(BuildContext context) {
    final double hand = SwipeNudgeVisual.handOpacity(progress);
    final Color surface = _surface;
    final Color ink = _ink;

    Widget caption(SwipeNudgeCaption which, double start, double end) {
      final double opacity =
          SwipeNudgeVisual.captionOpacity(progress, start: start, end: end);
      return Opacity(
        opacity: opacity,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(
              MemoriaGeometry.modalRadiusCompact * .6,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(color: tokens.cardShadow, blurRadius: 12),
            ],
          ),
          child: Text(
            SwipeNudgeVisual.caption(language, which),
            key: Key('swipe_nudge_caption_${which.name}'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ink,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ),
      );
    }

    return IgnorePointer(
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned.fill(
            child: Align(
              alignment: const Alignment(0, .04),
              child: Opacity(
                opacity: hand,
                child: SizedBox(
                  width: 44,
                  height: 48,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: <Widget>[
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: surface,
                          shape: BoxShape.circle,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: tokens.cardShadow,
                              blurRadius: 12,
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: -4,
                        left: 13,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: ink),
                            color: ink.withOpacity(.08),
                          ),
                        ),
                      ),
                      Icon(
                        Icons.front_hand_rounded,
                        size: 44,
                        color: ink,
                        key: const Key('swipe_nudge_hand'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                if (c.maxHeight <= 0) return const SizedBox.shrink();
                return Align(
                  alignment: Alignment(0, 1 + 36 / c.maxHeight),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: <Widget>[
                      caption(SwipeNudgeCaption.right, .06, .19),
                      caption(SwipeNudgeCaption.left, .29, .41),
                      caption(SwipeNudgeCaption.up, .54, .66),
                      caption(SwipeNudgeCaption.down, .76, .91),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
