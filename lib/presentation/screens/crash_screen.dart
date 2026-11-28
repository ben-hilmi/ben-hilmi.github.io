import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/error/app_logger.dart';
import '../../core/error/global_error_handler.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';

/// CRASH-UI tipografisi: tema [TextTheme] stillerinin üzerine uygulanan
/// tek boyut kaynağı (responsif ölçek MediaQuery.textScaler ile gelir).
const double _kTitleFontSize = 20;
const double _kMessageFontSize = 13;
const double _kLabelFontSize = 13;
const double _kDetailFontSize = 11;
const double _kCopiedFontSize = 12;

/// PRD v3 §14 — çöküş ekranı (7 dilde).
///
/// Reklam, PIN veya migrasyon ekranı açılmaz; yalnızca hata detayı kopyalama
/// ve Güvenli Mod seçenekleri sunulur.
class CrashScreen extends StatefulWidget {
  const CrashScreen({
    super.key,
    required this.report,
    required this.language,
    required this.onSafeMode,
    this.onBack,
  });

  final CrashReport report;
  final String language;
  final FutureOr<void> Function() onSafeMode;
  final VoidCallback? onBack;

  @override
  State<CrashScreen> createState() => _CrashScreenState();
}

class _CrashScreenState extends State<CrashScreen> {
  bool _copied = false;
  bool _detailsExpanded = false;
  bool _visible = false;
  bool _resetting = false;

  Future<void> _handleSafeMode() async {
    if (_resetting) return;
    setState(() => _resetting = true);
    try {
      MemoriaFeedback.kind(FeedbackKind.nav);
      await widget.onSafeMode();
    } on Object catch (error, stack) {
      AppLogger.warn('crash_safe_mode', error, stack);
    } finally {
      if (mounted) setState(() => _resetting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    // İlk frame'den sonra tetiklenir; reduced-motion açıksa süre sıfırdır.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings(widget.language);
    final ThemeTokens tokens = AppThemes.midnight;
    final ThemeData theme = tokens.toThemeData();
    final Color onAccent = ThemeAccents.accessibleAccentFill(tokens.id).color;
    final Color success = MemoriaSemanticColors.success(tokens.id);

    // WCAG 1.4.4: kullanıcı ölçeği 1.8'e kadar korunur; SingleChildScrollView
    // taşmayı zaten yönetiyor, 1.35 limiti gereksizdi.
    final TextScaler scaler = MediaQuery.textScalerOf(context)
        .clamp(minScaleFactor: .85, maxScaleFactor: 1.8);
    final Duration entrance = motionDuration(
      context,
      MemoriaGeometry.cardOpacity,
    );

    return Theme(
      data: theme,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: Scaffold(
          key: const Key('crash_screen'),
          backgroundColor: tokens.appBg,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: MemoriaGeometry.noticeMaxWidth,
                  ),
                  child: AnimatedOpacity(
                    opacity: _visible ? 1 : 0,
                    duration: entrance,
                    curve: smoothOutCurve,
                    child: AnimatedSlide(
                      offset: _visible ? Offset.zero : const Offset(0, .02),
                      duration: entrance,
                      curve: smoothOutCurve,
                      child: _card(s, tokens, theme, onAccent, success),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(
    AppStrings s,
    ThemeTokens tokens,
    ThemeData theme,
    Color onAccent,
    Color success,
  ) {
    // A13 — ham istisna metni yalnızca geliştirme derlemelerinde görünür.
    // Release kullanıcısı yerelleştirilmiş, insan okuyabilir bir mesaj görür;
    // tanılama paneli ve panoya kopyalama debug ile sınırlıdır.
    final String visibleMessage = kDebugMode
        ? widget.report.message
        : s.errorGeneric;
    final ButtonStyle actionStyle = ElevatedButton.styleFrom(
      minimumSize: const Size(0, MemoriaGeometry.minimumTouchTarget),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          MemoriaGeometry.modalRadiusCompact * .7,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(MemoriaGeometry.modalRadius),
        border: Border.all(color: tokens.danger.withValues(alpha: .26)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: tokens.cardShadowFocus,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tokens.danger.withValues(alpha: .12),
                border: Border.all(color: tokens.danger.withValues(alpha: .42)),
              ),
              child: Icon(Icons.error_outline, size: 28, color: tokens.danger),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            s.crashTitle,
            key: const Key('crash_title'),
            textAlign: TextAlign.center,
            style:
                theme.textTheme.titleLarge?.copyWith(
                  color: tokens.foreground,
                  fontSize: _kTitleFontSize,
                  fontWeight: FontWeight.w700,
                ) ??
                TextStyle(
                  color: tokens.foreground,
                  fontSize: _kTitleFontSize,
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 12),
          Semantics(
            container: true,
            liveRegion: true,
            label: visibleMessage,
            child: ExcludeSemantics(
              child: Text(
                visibleMessage,
                key: const Key('crash_message'),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style:
                    theme.textTheme.bodySmall?.copyWith(
                      color: tokens.secondaryText,
                      fontSize: _kMessageFontSize,
                    ) ??
                    TextStyle(
                      color: tokens.secondaryText,
                      fontSize: _kMessageFontSize,
                    ),
              ),
            ),
          ),
          if (kDebugMode) ...<Widget>[
            const SizedBox(height: 20),
            ExpansionTile(
              key: const Key('crash_details_tile'),
              initiallyExpanded: _detailsExpanded,
              onExpansionChanged: (bool expanded) =>
                  setState(() => _detailsExpanded = expanded),
              iconColor: tokens.highlight,
              collapsedIconColor: tokens.secondaryText,
              // accentSoft zaten %12 aksan taşıyor; tekrar alpha çarpanı
              // başarı vurgusunu neredeyse görünmez yapıyordu.
              backgroundColor: tokens.accentSoft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.modalRadiusCompact * .7,
                ),
              ),
              title: Text(
                s.copyDetails,
                style:
                    theme.textTheme.bodySmall?.copyWith(
                      color: tokens.secondaryText,
                      fontSize: _kLabelFontSize,
                    ) ??
                    TextStyle(
                      color: tokens.secondaryText,
                      fontSize: _kLabelFontSize,
                    ),
              ),
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    widget.report.detailsText,
                    key: const Key('crash_details'),
                    // `monospace` resolves to a host-OS font and breaks
                    // cross-platform goldens. Inherit the themed font family;
                    // golden tests override it with Ahem deterministically.
                    style:
                        theme.textTheme.bodySmall?.copyWith(
                          color: tokens.secondaryText,
                          fontSize: _kDetailFontSize,
                        ) ??
                        TextStyle(
                          color: tokens.secondaryText,
                          fontSize: _kDetailFontSize,
                        ),
                  ),
                ),
              ],
            ),
            if (_copied)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    s.copied,
                    key: const Key('crash_copied'),
                    textAlign: TextAlign.center,
                    style:
                        theme.textTheme.labelSmall?.copyWith(
                          color: success,
                          fontSize: _kCopiedFontSize,
                        ) ??
                        TextStyle(color: success, fontSize: _kCopiedFontSize),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              key: const Key('crash_copy'),
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: widget.report.detailsText),
                );
                MemoriaFeedback.kind(FeedbackKind.tap);
                if (mounted) setState(() => _copied = true);
              },
              style: actionStyle,
              icon: const Icon(Icons.copy),
              label: Text(s.copyDetails),
            ),
            const SizedBox(height: 8),
          ],
          if (!kDebugMode) const SizedBox(height: 20),
          ElevatedButton.icon(
            key: const Key('crash_safe_mode'),
            onPressed: _resetting ? null : _handleSafeMode,
            style: actionStyle.copyWith(
              backgroundColor: WidgetStateProperty.all<Color>(
                tokens.accentStrong,
              ),
              foregroundColor: WidgetStateProperty.all<Color>(onAccent),
            ),
            icon: const Icon(Icons.healing_outlined),
            label: Text(s.startSafeMode),
          ),
          if (widget.onBack != null) ...<Widget>[
            const SizedBox(height: 8),
            TextButton(
              key: const Key('crash_back'),
              onPressed: () {
                MemoriaFeedback.kind(FeedbackKind.nav);
                widget.onBack!();
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(0, MemoriaGeometry.minimumTouchTarget),
                foregroundColor: tokens.secondaryText,
              ),
              child: Text(s.backToApp),
            ),
          ],
        ],
      ),
    );
  }
}
