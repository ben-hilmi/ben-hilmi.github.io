/// Tüm kullanıcı metinleri için tek dil normalizasyonu.
///
/// Bilinmeyen dil/bölge kodları güvenli biçimde Türkçe'ye düşer.
abstract final class AppLocale {
  static const String fallback = 'tr';

  /// Çeviri satırlarının ([LocaleRow.values]) SABİT sırası.
  ///
  /// Dikkat: `AppConstants.supportedLanguages` ayarlar listesinin görüntülenme
  /// sırasıdır (`tr, en, de, pt, ja, ko, zh`) ve çeviri tablolarının sırası
  /// DEĞİLDİR (`tr, en, de, ja, ko, zh, pt`). Satır indisi için daima bu liste
  /// kullanılmalıdır; aksi halde pt/ja/ko/zh metinleri kayar.
  static const List<String> languages = <String>[
    'tr',
    'en',
    'de',
    'ja',
    'ko',
    'zh',
    'pt',
  ];

  static String canonical(String language) {
    final String code = language.trim().toLowerCase().split('-').first;
    return languages.contains(code) ? code : fallback;
  }

  /// 7 dil tablolarının ortak satır indisi (bilinmeyen dil = 0 / tr).
  static int index(String language) {
    final int i = languages.indexOf(canonical(language));
    return i < 0 ? 0 : i;
  }
}
