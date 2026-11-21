import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/ad_constants.dart';
import 'package:memoria_flutter/data/repositories/ad_repository_impl.dart';
import 'package:memoria_flutter/domain/services/ad_cadence_engine.dart';

void main() {
  late FakeAdRepository ads;
  late AdCadenceEngine engine;

  setUp(() {
    ads = FakeAdRepository();
    // Test günü sabitlenmeseydi gerçek takvim 20 Kasım'a geçince
    // `onDateChanged` içindeki yerel gün sıfırlaması beklenen kadansı bozardı.
    engine = AdCadenceEngine(ads: ads, now: () => DateTime(2026, 11, 19));
    engine.onLocalDayChanged('2026-11-19');
  });

  String day(int i) =>
      '2026-${(11 + i ~/ 28).toString().padLeft(2, '0')}-'
      '${(1 + i % 28).toString().padLeft(2, '0')}';

  Future<void> swipeRange(int start, int count) async {
    for (int i = start; i < start + count; i++) {
      await engine.onDateChanged(day(i));
    }
  }

  test('ilk reklam 3. farklı tarihte gösterilir', () async {
    await swipeRange(0, 2);
    expect(ads.interstitialShows, 0);
    await engine.onDateChanged(day(2));
    expect(ads.interstitialShows, 1);
    expect(engine.adsShownToday, 1);
  });

  test('aynı tarihe dönüş sayaç artırmaz', () async {
    await engine.onDateChanged(day(0));
    await engine.onDateChanged(day(0));
    await engine.onDateChanged(day(0));
    expect(engine.distinctSwipesToday, 1);
    expect(ads.interstitialShows, 0);
  });

  test('sonrasında her 5 yeni tarihte bir reklam', () async {
    await swipeRange(0, 3); // 1. reklam
    await swipeRange(3, 4); // 4 yeni tarih → 2. reklam yok
    expect(ads.interstitialShows, 1);
    await engine.onDateChanged(day(7));
    expect(ads.interstitialShows, 2);
    expect(engine.adsShownToday, 2);
  });

  test('klavye açıkken reklam ertelenir', () async {
    engine.setKeyboardVisible(true);
    await swipeRange(0, 5);
    expect(ads.interstitialShows, 0);
    expect(engine.distinctSwipesToday, 0);

    engine.setKeyboardVisible(false);
    // Aynı tarihler ziyaret edilmiş sayılır; yeni tarihlerle devam edilir.
    await swipeRange(5, 2);
    expect(ads.interstitialShows, 0);
    await engine.onDateChanged(day(7));
    expect(ads.interstitialShows, 1);
  });

  test('günlük üst sınır 12', () async {
    await swipeRange(0, 100);
    expect(ads.interstitialShows, AdConstants.dailyCap);
    expect(engine.adsShownToday, AdConstants.dailyCap);
  });

  test('reklam yüklenemediğinde sayaç yanmaz', () async {
    ads.interstitialReady = false;
    await swipeRange(0, 3);
    expect(ads.interstitialShows, 0);
    expect(ads.interstitialLoads, 1);
    expect(engine.adsShownToday, 0);

    await engine.onDateChanged(day(3));
    expect(ads.interstitialShows, 1);
  });

  test('gösterim başarısızsa sayaç yakılmaz', () async {
    ads.interstitialSucceeds = false;
    await swipeRange(0, 4);
    expect(ads.interstitialShows, 2);
    expect(engine.adsShownToday, 0);
  });

  test('UMP onayı yoksa reklam isteği atılmaz', () async {
    ads.consent = false;
    await swipeRange(0, 10);
    expect(ads.interstitialShows, 0);
    expect(ads.interstitialLoads, 0);
  });

  test('yerel gün değişince sayaçlar sıfırlanır', () async {
    await swipeRange(0, 3);
    expect(ads.interstitialShows, 1);

    engine.onLocalDayChanged('2026-11-20');
    expect(engine.distinctSwipesToday, 0);
    expect(engine.adsShownToday, 0);

    await swipeRange(0, 3);
    expect(ads.interstitialShows, 2);
  });

  test('görünüm değiştirme aksiyonu da kadansa girer', () async {
    await engine.onInterstitialAction();
    await engine.onInterstitialAction();
    expect(ads.interstitialShows, 0);
    await engine.onInterstitialAction();
    expect(ads.interstitialShows, 1);
  });
}
