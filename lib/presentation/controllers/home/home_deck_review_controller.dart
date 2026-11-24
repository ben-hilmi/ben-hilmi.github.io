// Kamu API'sindeki callback adları ile özel alan adları farklıdır; enjeksiyon
// noktaları okunabilir kalsın diye initializing formal yerine eşleme kullanılır.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import '../../../core/constants/theme_tokens.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../data/datasources/preferences.dart';
import '../../../domain/services/review_prompt.dart';

/// Vite `useReviewPrompt` akışını `HomeDeck` dışında tutar.
///
/// 1200 ms gecikme, etkileşim bloğu ve kalıcı `done` işareti aynen korunur.
/// Modal gösterimi widget katmanından enjekte edilir; bu sınıf `BuildContext`
/// tutmaz.
class HomeDeckReviewController {
  HomeDeckReviewController({
    required PreferencesStore prefs,
    required bool Function() isActive,
    required bool Function() isBlocked,
    required String Function() language,
    required ThemeTokens Function() tokens,
    required Future<void> Function(
      AppStrings strings,
      ThemeTokens tokens,
      PreferencesStore prefs,
    )
    showModal,
  }) : _prefs = prefs,
       _isActive = isActive,
       _isBlocked = isBlocked,
       _language = language,
       _tokens = tokens,
       _showModal = showModal;

  static const Duration promptDelay = Duration(milliseconds: 1200);

  final PreferencesStore _prefs;
  final bool Function() _isActive;
  final bool Function() _isBlocked;
  final String Function() _language;
  final ThemeTokens Function() _tokens;
  final Future<void> Function(
    AppStrings strings,
    ThemeTokens tokens,
    PreferencesStore prefs,
  )
  _showModal;

  Timer? _timer;

  /// Test ve teşhis için: bekleyen bir değerlendirme isteği var mı?
  bool get hasScheduledPrompt => _timer?.isActive ?? false;

  Future<void> recordNoteAndMaybeReview({bool allowPrompt = true}) async {
    try {
      final ReviewState state = ReviewState.fromRaw(
        await _prefs.read(ReviewPrompt.storageKey),
      );
      if (state.done) return;
      final ReviewState next = state.recordNote();
      await _prefs.write(ReviewPrompt.storageKey, next.raw);
      if (allowPrompt && ReviewPrompt.shouldPrompt(next)) _schedulePrompt();
    } on Object {
      // Tercih yazılamazsa değerlendirme isteği günlüğü engellemez.
    }
  }

  void _schedulePrompt() {
    // Dil, istek anında yakalanır; gecikme boyunca değişse bile Vite akışı
    // aynı metni gösterir.
    final AppStrings strings = AppStrings(_language());
    _timer?.cancel();
    _timer = Timer(promptDelay, () async {
      if (!_isActive() || _isBlocked()) return;
      try {
        await _showModal(strings, _tokens(), _prefs);
      } on Object {
        // Play Store açılamasa bile durum işaretlenir; akış devam eder.
      }
    });
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
