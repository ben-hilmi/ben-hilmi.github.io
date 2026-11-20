/// v120 `dateUtils.js` karşılığı. `dateKey` her dilde `YYYY-MM-DD` kalır.
abstract final class JournalDateUtils {
  static String key(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  static String todayKey() => key(DateTime.now());

  static DateTime parse(String dateKey) =>
      DateTime.parse('${dateKey}T00:00:00');

  static DateTime addDays(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  /// Artık yıl güvenli ±1 yıl geçişi (v120 `addYears`).
  static DateTime addYears(DateTime date, int years) {
    final int targetYear = date.year + years;
    final int lastDay = DateTime(targetYear, date.month + 1, 0).day;
    final int day = date.day < lastDay ? date.day : lastDay;
    return DateTime(targetYear, date.month, day);
  }
}
