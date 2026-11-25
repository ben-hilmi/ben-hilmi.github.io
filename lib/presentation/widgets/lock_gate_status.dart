import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/i18n/lock_strings.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';

/// Açılış/kilit doğrulaması tamamlanana kadar gösterilen nötr kapı.
///
/// `unknown` durumunda yalnızca uygulama arka planı çizilir; kullanıcıya
/// doğrulama yazısı gösterilmez. PIN tuş takımı yalnızca kesin bir kilit
/// modunda çizilir; `initFailed` durumunda ise hata + retry ekranı gösterilir.
/// Özel içerik her iki durumda da gizli tutulur.
class LockGateStatus extends StatelessWidget {
  const LockGateStatus.checking({
    super.key,
    required this.tokens,
    required this.language,
  }) : error = null,
       onRetry = null;

  const LockGateStatus.failed({
    super.key,
    required this.tokens,
    required this.language,
    required this.error,
    required this.onRetry,
  });

  final ThemeTokens tokens;
  final String language;
  final String? error;
  final VoidCallback? onRetry;

  bool get _failed => onRetry != null;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = tokens;
    if (!_failed) {
      // Kısa özel içerik gizleme penceresi: yazı, ikon veya ilerleme yok.
      return Scaffold(backgroundColor: t.appBg, body: const SizedBox.expand());
    }

    final AppStrings strings = AppStrings(language);
    final String title = LockStrings(language).lockFailed;
    final String detail = error ?? strings.errorGeneric;

    return Scaffold(
      backgroundColor: t.appBg,
      body: SafeArea(
        child: Center(
          child: Semantics(
            container: true,
            label: title,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: MemoriaGeometry.pinCardMaxWidth,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.auto_stories_rounded,
                    size: 18,
                    color: t.secondaryText.withValues(alpha: .7),
                  ),
                  const SizedBox(height: 10),
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 52,
                    color: t.highlight,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: t.extras.modalText,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.01,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    detail,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: t.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextButton.icon(
                    key: const Key('lock_gate_retry'),
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(strings.retry),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
