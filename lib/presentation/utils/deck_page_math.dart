import '../../core/utils/date_utils.dart';

/// `PageView` indeksleri ile `dateKey` arasındaki birebir dönüşüm.
///
/// Vite `useCardSwiper` sonsuz görünen bir eksen kullanır; Flutter'da aynı
/// etki, bugünü `100000` indeksine yerleştirerek elde edilir. Saf olduğu için
/// mevcut `_indexFor` / `_keyForIndex` davranışı doğrudan test edilebilir.
abstract final class DeckPageMath {
  static const int baseIndex = 100000;

  static int indexFor(String dateKey, {String? todayKey}) {
    final String anchor = todayKey ?? JournalDateUtils.todayKey();
    final int delta = JournalDateUtils.parse(dateKey)
        .difference(
          JournalDateUtils.parse(anchor),
        )
        .inDays;
    return baseIndex + delta;
  }

  static String keyForIndex(int index, {String? todayKey}) {
    final String anchor = todayKey ?? JournalDateUtils.todayKey();
    return JournalDateUtils.key(
      JournalDateUtils.addDays(
        JournalDateUtils.parse(anchor),
        index - baseIndex,
      ),
    );
  }
}
