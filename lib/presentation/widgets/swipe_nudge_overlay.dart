import 'package:material_ui/material_ui.dart';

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

  /// Yüzey ve mürekkep tema token'larından gelir; 8 ayrı theme-id kolu
  /// kaldırıldı. `modalBg` kart yüzeyinden ayrışan tek cam katmanı,
  /// `foreground` ise 6 temanın tamamında AA kontrastlı okunur renk.
  Color get _surface => tokens.modalBg;

  Color get _ink => tokens.foreground;

  @override
  Widget build(BuildContext context) {
    final double hand = SwipeNudgeVisual.handOpacity(progress);
    final Color surface = _surface;
    final Color ink = _ink;

    /// Metin kendi kaydırma yönüne yerleştirilir: sağa kaydır → sağda,
    /// sola → solda, yukarı → üstte, aşağı → altta. Dar kartlarda taşmaması
    /// için genişlik sınırlanır, uzun etiketler iki satıra sarılır.
    Widget caption(
      SwipeNudgeCaption which,
      double start,
      double end,
      Offset offset,
    ) {
      final double opacity = SwipeNudgeVisual.captionOpacity(
        progress,
        start: start,
        end: end,
      );
      return Transform.translate(
        offset: offset,
        child: Opacity(
          opacity: opacity,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            constraints: const BoxConstraints(maxWidth: 116),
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
                fontSize: 11,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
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
                            BoxShadow(color: tokens.cardShadow, blurRadius: 12),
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
                            color: ink.withValues(alpha: .08),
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
          // Eski `1 + 36 / maxHeight` hizası metinleri kartın dışına atıyordu.
          // Artık dört metin de elin etrafında, kendi yönünde durur.
          Positioned.fill(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final double dx = c.maxWidth * .25;
                // Dikey metinler yatay olanlardan daha yakın durur; elin
                // hemen üstü/altı hissini verir.
                final double dy = c.maxHeight * .22;
                return Align(
                  alignment: const Alignment(0, .04),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: <Widget>[
                      caption(
                        SwipeNudgeCaption.right,
                        .06,
                        .19,
                        Offset(dx, 0),
                      ),
                      caption(
                        SwipeNudgeCaption.left,
                        .29,
                        .41,
                        Offset(-dx, 0),
                      ),
                      caption(SwipeNudgeCaption.up, .54, .66, Offset(0, -dy)),
                      caption(
                        SwipeNudgeCaption.down,
                        .76,
                        .91,
                        Offset(0, dy),
                      ),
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

// Yüzey/mürekkep 8 theme-id kolu yerine modalBg + foreground token'larından.
// Caption ve el göstergesi aynı cam yüzeyini ve aynı okunur mürekkebi kullanır.
