import 'app_locale.dart';
import 'app_strings.dart';

/// Zaman çizelgesi için tarih biçimlendirme yardımcısı.
///
/// Tüm kullanıcı metinleri tek kaynak olan [AppStrings] üzerinden gelir;
/// burada yalnızca JS `dict.days/months` dizilerinin karşılığı ve ay/yıl
/// etiketi üretimi bulunur.
class TimelineStrings {
  const TimelineStrings(this.language);

  final String language;

  AppStrings get _strings => AppStrings(language);

  /// Bölge kodları ve bilinmeyen diller için tek normalizasyon kaynağı.
  String get _code => AppLocale.canonical(language);

  /// Vite `dict.timelineTitle`.
  String get title => _strings.timelineTitle;

  /// Vite `dict.timelineSubtitle(count)`.
  String subtitle(int count) => _strings.timelineSubtitle(count);

  /// Vite `dict.totalMemories(count)` — en/de/pt tekil çoğul ayrımı yapar.
  String totalMemories(int count) => _strings.timelineTotalMemories(count);

  /// Vite `dict.emptyText`.
  String get emptyText => _strings.timelineEmpty;

  /// Vite `dict.close` (AppStrings.close ile aynı değerler).
  String get close => _strings.close;

  /// Vite `dict.days` — Pazar ile başlar, JS `Date.getDay()` sırası.
  List<String> get days => _days[_code] ?? _days[AppLocale.fallback]!;

  /// Vite `dict.months` — Ocak ile başlar.
  List<String> get months => _months[_code] ?? _months[AppLocale.fallback]!;

  /// JS `dict.days[d.getDay()]` karşılığı (Dart `weekday`: Pzt=1, Paz=7).
  String weekday(DateTime date) => days[date.weekday % 7];

  /// JS `String(dict.months[d.getMonth()] || "").slice(0,3).toUpperCase()`.
  String shortMonth(int month) {
    final String name = months[(month - 1).clamp(0, 11)];
    return name.substring(0, name.length < 3 ? name.length : 3).toUpperCase();
  }

  /// `Intl.DateTimeFormat(lang, { month: "long", year: "numeric" })`
  /// çıktısının 7 dil için birebir karşılığı (başlık alt satırı).
  String monthYearLabel(int year, int month) {
    final int m = month.clamp(1, 12);
    switch (_code) {
      case 'ja':
      case 'zh':
        return '$year年$m月';
      case 'ko':
        return '$year년 $m월';
      case 'pt':
        return '${months[m - 1].toLowerCase()} de $year';
      default:
        return '${months[m - 1]} $year';
    }
  }

  static const Map<String, List<String>> _days = <String, List<String>>{
    'tr': <String>[
      'Pazar',
      'Pazartesi',
      'Salı',
      'Çarşamba',
      'Perşembe',
      'Cuma',
      'Cumartesi',
    ],
    'en': <String>[
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ],
    'de': <String>[
      'Sonntag',
      'Montag',
      'Dienstag',
      'Mittwoch',
      'Donnerstag',
      'Freitag',
      'Samstag',
    ],
    'ja': <String>['日曜日', '月曜日', '火曜日', '水曜日', '木曜日', '金曜日', '土曜日'],
    'ko': <String>['일요일', '월요일', '화요일', '수요일', '목요일', '금요일', '토요일'],
    'zh': <String>['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'],
    'pt': <String>[
      'Domingo',
      'Segunda-feira',
      'Terça-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sábado',
    ],
  };

  static const Map<String, List<String>> _months = <String, List<String>>{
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
}
