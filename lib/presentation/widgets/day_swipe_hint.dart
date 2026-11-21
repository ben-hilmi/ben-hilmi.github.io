import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_locale.dart';
import 'memoria_blobs.dart';

/// Vite `daySwipeHintCopy.js` — 7 dilde kaydırma ipucu metinleri.
class DaySwipeHintCopy {
  const DaySwipeHintCopy({
    required this.swipe,
    required this.next,
    required this.previous,
    required this.nextLabel,
    required this.previousLabel,
  });

  final String swipe;
  final String next;
  final String previous;
  final String nextLabel;
  final String previousLabel;

  static const Map<String, DaySwipeHintCopy> all = <String, DaySwipeHintCopy>{
    'tr': DaySwipeHintCopy(
      swipe: 'için kaydır',
      next: 'Sonraki gün',
      previous: 'Önceki gün',
      nextLabel: 'Sonraki gün için sola kaydır',
      previousLabel: 'Önceki gün için sağa kaydır',
    ),
    'en': DaySwipeHintCopy(
      swipe: 'Swipe to view',
      next: 'Next day',
      previous: 'Previous day',
      nextLabel: 'Swipe left for the next day',
      previousLabel: 'Swipe right for the previous day',
    ),
    'de': DaySwipeHintCopy(
      swipe: 'Wischen',
      next: 'Nächster Tag',
      previous: 'Vorheriger Tag',
      nextLabel: 'Für den nächsten Tag nach links wischen',
      previousLabel: 'Für den vorherigen Tag nach rechts wischen',
    ),
    'ja': DaySwipeHintCopy(
      swipe: 'スワイプ',
      next: '翌日',
      previous: '前日',
      nextLabel: '左にスワイプして翌日へ',
      previousLabel: '右にスワイプして前日へ',
    ),
    'ko': DaySwipeHintCopy(
      swipe: '밀어서 보기',
      next: '다음 날',
      previous: '이전 날',
      nextLabel: '왼쪽으로 밀어 다음 날 보기',
      previousLabel: '오른쪽으로 밀어 이전 날 보기',
    ),
    'zh': DaySwipeHintCopy(
      swipe: '滑动查看',
      next: '下一天',
      previous: '上一天',
      nextLabel: '向左滑动查看下一天',
      previousLabel: '向右滑动查看上一天',
    ),
    'pt': DaySwipeHintCopy(
      swipe: 'Deslize',
      next: 'Próximo dia',
      previous: 'Dia anterior',
      nextLabel: 'Deslize para a esquerda para o próximo dia',
      previousLabel: 'Deslize para a direita para o dia anterior',
    ),
  };

  factory DaySwipeHintCopy.forLanguage(String language) =>
      all[AppLocale.canonical(language)] ?? all[AppLocale.fallback]!;
}

/// Vite `JournalDayStage.jsx` `.day-swipe-preview-hint` + `gestures.css`
/// karşılığı: ilk rehber kapanışından sonra 72 saat boyunca kartın altında
/// görünen, yatay kaydırmada kalıcı olarak kaybolan çift yönlü ipucu.
///
/// `pointer-events: none` olduğu için dokunuşlar kart destesine geçer.
class DaySwipeHint extends StatefulWidget {
  const DaySwipeHint({super.key, required this.tokens, required this.language});

  final ThemeTokens tokens;
  final String language;

  @override
  State<DaySwipeHint> createState() => _DaySwipeHintState();
}

class _DaySwipeHintState extends State<DaySwipeHint>
    with SingleTickerProviderStateMixin {
  /// Vite: 2400ms ease-in-out, 250/850/1450/2050ms gecikme, 2 tekrar.
  /// `CurvedAnimation` her oluşturuluşta `_pulse`'a bir status listener ekler;
  /// kare başına yeniden yaratılırsa dinleyici sızıntısı oluşur. Bu yüzden
  /// dört animasyon bir kez kurulup önbelleğe alınır.
  static const List<int> _chevronDelays = <int>[250, 850, 1450, 2050];
  static const int _chevronPulseSpan = 4800;

  late final AnimationController _pulse;
  late final List<CurvedAnimation> _chevronAnimations;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: MemoriaGeometry.dayHintPulse,
    );
    final double total = MemoriaGeometry.dayHintPulse.inMilliseconds.toDouble();
    _chevronAnimations = <CurvedAnimation>[
      for (final int delay in _chevronDelays)
        CurvedAnimation(
          parent: _pulse,
          curve: Interval(
            delay / total,
            (delay + _chevronPulseSpan) / total,
            curve: Curves.easeInOut,
          ),
        ),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool enabled =
        MemoriaBlobs.animationsEnabled &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (enabled == _animating) return;
    _animating = enabled;
    if (enabled) {
      _pulse.forward(from: 0);
    } else {
      _pulse.stop();
      _pulse.reset();
    }
  }

  @override
  void dispose() {
    for (final CurvedAnimation animation in _chevronAnimations) {
      animation.dispose();
    }
    _pulse.dispose();
    super.dispose();
  }

  Widget _chevrons(bool left) {
    final ThemeTokens t = widget.tokens;
    // Vite: stroke taban `accentBorder`, nabız rengi `accent` (`highlight`).
    final Color base = t.accentBorder;
    final Color pulse = t.highlight;
    // Vite: iki 28px svg, `svg + svg { margin-inline-start: -12px }`.
    // Flutter ikon kutusu 28px olduğu için ikinci ok 16px kaydırılır;
    // grup genişliği 44px olur ve sağ ok grubu ekstra kaydırma almaz.
    return SizedBox(
      key: Key(
        left ? 'day_swipe_hint_previous_arrows' : 'day_swipe_hint_next_arrows',
      ),
      width: MemoriaGeometry.dayHintArrowClusterWidth,
      height: MemoriaGeometry.dayHintArrowSize,
      child: Stack(
        children: <Widget>[
          for (int i = 0; i < 2; i++)
            Positioned(
              left:
                  i *
                  (MemoriaGeometry.dayHintArrowSize -
                      MemoriaGeometry.dayHintArrowOverlap),
              child: AnimatedBuilder(
                animation: _chevronAnimations[left ? i : i + 2],
                builder: (BuildContext context, Widget? child) {
                  final Animation<double> a =
                      _chevronAnimations[left ? i : i + 2];
                  final double phase = (a.value * 2) % 1;
                  final double bump = phase < 0.25
                      ? 1 + 0.16 * (phase / 0.25)
                      : phase < 0.5
                      ? 1 + 0.16 * ((0.5 - phase) / 0.25)
                      : 1.0;
                  final double amount = _animating
                      ? ((bump - 1) / 0.16).clamp(0.0, 1.0).toDouble()
                      : 0.0;
                  return Transform.scale(
                    scale: _animating ? bump : 1.0,
                    child: Opacity(
                      opacity: 0.65 + 0.35 * amount,
                      child: Icon(
                        left ? Icons.chevron_left : Icons.chevron_right,
                        size: MemoriaGeometry.dayHintArrowSize,
                        color: Color.lerp(base, pulse, amount),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _direction(DaySwipeHintCopy c, bool previous, double fontSize) {
    final ThemeTokens t = widget.tokens;
    final TextStyle style = TextStyle(
      color: t.dateText,
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: 1.35,
    );
    // Vite `.day-swipe-hint-text`: flex column, gap 1px, her satır nowrap.
    final Widget text = Column(
      key: Key(
        previous ? 'day_swipe_hint_previous_text' : 'day_swipe_hint_next_text',
      ),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Text(
          previous ? c.previous : c.next,
          textAlign: TextAlign.center,
          softWrap: false,
          style: style,
        ),
        const SizedBox(height: MemoriaGeometry.dayHintTextGap),
        Text(
          c.swipe,
          textAlign: TextAlign.center,
          softWrap: false,
          style: style,
        ),
      ],
    );
    // Vite `.day-swipe-hint-direction`: flex center, gap 4px. Sol grupta
    // ok→metin, sağ grupta metin→ok sırası kullanılır.
    return Semantics(
      label: previous ? c.previousLabel : c.nextLabel,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          if (previous) _chevrons(true),
          if (previous)
            const SizedBox(width: MemoriaGeometry.dayHintDirectionGap),
          Flexible(child: text),
          if (!previous)
            const SizedBox(width: MemoriaGeometry.dayHintDirectionGap),
          if (!previous) _chevrons(false),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DaySwipeHintCopy c = DaySwipeHintCopy.forLanguage(widget.language);
    return Positioned.fill(
      child: IgnorePointer(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            // Vite: `inset-inline: calc((100% - --day-card-width) / 2 + 12px)`.
            final double cardWidth = MemoriaGeometry.cardWidth(
              constraints.maxWidth,
            );
            final double inset =
                (constraints.maxWidth - cardWidth) / 2 +
                MemoriaGeometry.dayHintInsetExtra;
            // Vite: `clamp(8px, 3vw, 16px)` / `clamp(10px, 2.9vw, 12px)`.
            final double columnGap =
                (constraints.maxWidth * MemoriaGeometry.dayHintColumnGapVw)
                    .clamp(
                      MemoriaGeometry.dayHintColumnGapMin,
                      MemoriaGeometry.dayHintColumnGapMax,
                    )
                    .toDouble();
            final double fontSize =
                (constraints.maxWidth * MemoriaGeometry.dayHintFontSizeVw)
                    .clamp(
                      MemoriaGeometry.dayHintFontSizeMin,
                      MemoriaGeometry.dayHintFontSizeMax,
                    )
                    .toDouble();
            return Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  inset,
                  0,
                  inset,
                  MemoriaGeometry.dayHintBottom,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(child: _direction(c, true, fontSize)),
                    SizedBox(width: columnGap),
                    Expanded(child: _direction(c, false, fontSize)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
