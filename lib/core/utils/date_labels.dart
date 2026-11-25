import '../i18n/app_locale.dart';

/// v120 `translations.js` tarih gösterimi kuralları (PRD v3 §11).
/// `dateKey` her dilde `YYYY-MM-DD` kalır; yalnızca gösterim değişir.
abstract final class DateLabels {
  static const Map<String, List<String>> months = <String, List<String>>{
    'tr': <String>[
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık',
    ],
    'en': <String>[
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ],
    'de': <String>[
      'Januar',
      'Februar',
      'März',
      'April',
      'Mai',
      'Juni',
      'Juli',
      'August',
      'September',
      'Oktober',
      'November',
      'Dezember',
    ],
    'ja': <String>[
      '1月',
      '2月',
      '3月',
      '4月',
      '5月',
      '6月',
      '7月',
      '8月',
      '9月',
      '10月',
      '11月',
      '12月',
    ],
    'ko': <String>[
      '1월',
      '2월',
      '3월',
      '4월',
      '5월',
      '6월',
      '7월',
      '8월',
      '9월',
      '10월',
      '11월',
      '12월',
    ],
    'zh': <String>[
      '1月',
      '2月',
      '3月',
      '4月',
      '5月',
      '6月',
      '7月',
      '8月',
      '9月',
      '10月',
      '11月',
      '12月',
    ],
    // Vite `locales/pt.js:88-89` — 7. dil.
    'pt': <String>[
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ],
  };

  /// Ay sınırı bağlamı (hayalet gün göstergesi) için kısaltılmış ay adları.
  /// `months` ile aynı 7 dil ve sıralama; CJK dillerinde tam ay adı zaten
  /// kısa olduğu için `months` ile aynıdır.
  static const Map<String, List<String>> monthAbbrevs = <String, List<String>>{
    'tr': <String>[
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara',
    ],
    'en': <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ],
    'de': <String>[
      'Jan',
      'Feb',
      'Mär',
      'Apr',
      'Mai',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Okt',
      'Nov',
      'Dez',
    ],
    'ja': <String>[
      '1月',
      '2月',
      '3月',
      '4月',
      '5月',
      '6月',
      '7月',
      '8月',
      '9月',
      '10月',
      '11月',
      '12月',
    ],
    'ko': <String>[
      '1월',
      '2월',
      '3월',
      '4월',
      '5월',
      '6월',
      '7월',
      '8월',
      '9월',
      '10월',
      '11월',
      '12월',
    ],
    'zh': <String>[
      '1月',
      '2月',
      '3月',
      '4月',
      '5月',
      '6月',
      '7月',
      '8月',
      '9月',
      '10月',
      '11月',
      '12月',
    ],
    'pt': <String>[
      'Jan',
      'Fev',
      'Mar',
      'Abr',
      'Mai',
      'Jun',
      'Jul',
      'Ago',
      'Set',
      'Out',
      'Nov',
      'Dez',
    ],
  };

  static const Map<String, List<String>> weekdays = <String, List<String>>{
    'tr': <String>['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'],
    'en': <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
    'de': <String>['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'],
    'ja': <String>['月', '火', '水', '木', '金', '土', '日'],
    'ko': <String>['월', '화', '수', '목', '금', '토', '일'],
    'zh': <String>['一', '二', '三', '四', '五', '六', '日'],
    // Vite `days` dizisi Pazar ile başlar; Flutter Monday-first sırasına çevrildi.
    'pt': <String>['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'],
  };

  static String monthName(int month, String language) {
    final String code = AppLocale.canonical(language);
    final List<String> list = months[code] ?? months[AppLocale.fallback]!;
    return list[(month - 1).clamp(0, 11)];
  }

  /// Ay sınırı bağlamı için kısaltılmış ay adı (`'Kas'`, `'Nov'`, `'11月'`).
  static String monthAbbrev(int month, String language) {
    final String code = AppLocale.canonical(language);
    final List<String> list =
        monthAbbrevs[code] ?? monthAbbrevs[AppLocale.fallback]!;
    return list[(month - 1).clamp(0, 11)];
  }

  static String weekday(DateTime date, String language) {
    final String code = AppLocale.canonical(language);
    final List<String> list = weekdays[code] ?? weekdays[AppLocale.fallback]!;
    return list[date.weekday - 1];
  }

  static String longDate(DateTime date, String language) {
    final String month = monthName(date.month, language);
    final int day = date.day;
    final int year = date.year;
    return switch (AppLocale.canonical(language)) {
      'en' => '$month $day, $year',
      'de' => '$day. $month $year',
      'pt' => '$day de ${month.toLowerCase()} de $year',
      'ja' || 'zh' => '$year年$month$day日',
      'ko' => '$year년 $month $day일',
      _ => '$day $month $year',
    };
  }

  /// PRD §11: ja/zh/ko → Y.M.D, en → M.D.Y, diğer → D.M.Y.
  static String format(String dateKey, String language) {
    final List<String> parts = dateKey.split('-');
    final String y = parts[0];
    final String m = parts[1].replaceFirst(RegExp(r'^0'), '');
    final String d = parts[2].replaceFirst(RegExp(r'^0'), '');
    switch (AppLocale.canonical(language)) {
      case 'ja':
      case 'zh':
      case 'ko':
        return '$y.$m.$d';
      case 'en':
        return '$m/$d/$y';
      default:
        return '$d.$m.$y';
    }
  }
}
