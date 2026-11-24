import '../../core/constants/ad_constants.dart';
import '../repositories/ad_repository.dart';

/// PRD v3 §12.2 — 3-5 kadans motoru.
///
/// Saf Dart olduğu için doğrudan unit test edilir. Reklam gösterimi yalnızca
/// farklı tarih gezintilerinde ve açıkça izin verilen aksiyonlarda tetiklenir;
/// klavye açıkken veya UMP onayı yoksa reklam isteği atılmaz.
class AdCadenceEngine {
  AdCadenceEngine({
    required this.ads,
    DateTime Function()? now,
    Future<int> Function()? readShownCount,
    Future<void> Function(int count)? writeShownCount,
  }) : _now = now ?? DateTime.now,
       // Genel hook adları korunurken alanlar özel tutulur.
       // ignore: prefer_initializing_formals
       _readShownCount = readShownCount,
       // ignore: prefer_initializing_formals
       _writeShownCount = writeShownCount;

  final AdRepository ads;
  final DateTime Function() _now;
  final Future<int> Function()? _readShownCount;
  final Future<void> Function(int)? _writeShownCount;
  final Set<String> _visitedDates = <String>{};

  String? _restoreDay;
  Future<int>? _restoreFuture;

  String? _localDay;
  int _distinctSwipesToday = 0;
  int _adsShownToday = 0;
  bool _keyboardVisible = false;

  int get distinctSwipesToday => _distinctSwipesToday;
  int get adsShownToday => _adsShownToday;

  void setKeyboardVisible(bool visible) => _keyboardVisible = visible;

  /// Yerel gün değiştiğinde sayaçlar sıfırlanır.
  void onLocalDayChanged(String todayKey) {
    if (todayKey == _localDay) return;
    _localDay = todayKey;
    _visitedDates.clear();
    _distinctSwipesToday = 0;
    _adsShownToday = 0;
    // Kalıcı sayaç async okunur; ilk aksiyondan önce [_restoreShownCount]
    // ile beklenir, böylece restart sonrası ek reklam gösterilmez.
    final Future<int> Function()? read = _readShownCount;
    _restoreFuture = read == null ? null : read();
    _restoreDay = todayKey;
  }

  Future<void> _restoreShownCount() async {
    final Future<int>? pending = _restoreFuture;
    final String? day = _restoreDay;
    if (pending == null || day == null) return;
    _restoreFuture = null;
    _restoreDay = null;
    try {
      final int count = await pending;
      if (day != _localDay) return;
      if (count < 0) {
        _adsShownToday = 0;
      } else if (count > AdConstants.dailyCap) {
        _adsShownToday = AdConstants.dailyCap;
      } else {
        _adsShownToday = count;
      }
    } on Object {
      // Depolama okunamazsa sayaç sıfırdan devam eder; kadans durmaz.
    }
  }

  Future<void> onDateChanged(String dateKey) async {
    onLocalDayChanged(_todayKey());
    if (!_visitedDates.add(dateKey)) return;
    await _countAndMaybeShow();
  }

  /// "Rastgele anı" / görünüm değiştirme gibi aksiyonlar için.
  Future<void> onInterstitialAction() async {
    onLocalDayChanged(_todayKey());
    await _countAndMaybeShow();
  }

  String _todayKey() {
    final DateTime now = _now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _countAndMaybeShow() async {
    if (_keyboardVisible) return;
    await _restoreShownCount();
    _distinctSwipesToday++;

    if (_adsShownToday >= AdConstants.dailyCap) return;
    final int threshold =
        AdConstants.firstAdAtDistinctDays +
        AdConstants.adInterval * _adsShownToday;
    if (_distinctSwipesToday < threshold) return;
    if (!ads.canRequestAds) return;

    // E10: yüklenemeyen reklam sayaç yakmaz; bir sonraki gezintide tekrar dener.
    if (!ads.isInterstitialReady) {
      await ads.loadInterstitial();
      return;
    }

    final bool shown = await ads.showInterstitial();
    if (shown) {
      _adsShownToday++;
      final Future<void> Function(int)? write = _writeShownCount;
      if (write != null) {
        try {
          await write(_adsShownToday);
        } on Object {
          // Kalıcılık hatası gerçekleşen gösterimi geri almaz.
        }
      }
    }
    await ads.loadInterstitial();
  }
}
