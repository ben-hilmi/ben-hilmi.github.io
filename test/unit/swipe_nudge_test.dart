import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/domain/services/swipe_nudge.dart';

void main() {
  test('rehber ziyareti başına tek hak verir ve her açılışta sıfırlanır', () {
    final SwipeNudge nudge = SwipeNudge();
    addTearDown(nudge.dispose);

    expect(nudge.requestNudge(), isFalse);
    nudge.setOnboardingOpen(true);
    expect(nudge.requestNudge(), isTrue);
    expect(nudge.requestNudge(), isFalse);

    nudge.setOnboardingOpen(true);
    expect(nudge.consumed, isFalse);
    expect(nudge.requestNudge(), isTrue);
  });

  test('900 ms sonra başlar, 7600 ms sonra kapanır', () {
    fakeAsync((FakeAsync async) {
      int starts = 0;
      int stops = 0;
      final SwipeNudge nudge = SwipeNudge(
        onStart: () => starts++,
        onStop: () => stops++,
      );
      nudge.setOnboardingOpen(true);
      nudge.requestNudge();
      nudge.setOnboardingOpen(false);

      async.elapse(const Duration(milliseconds: 899));
      expect(nudge.isNudging.value, isFalse);
      async.elapse(const Duration(milliseconds: 1));
      expect(nudge.isNudging.value, isTrue);
      expect(starts, 1);

      async.elapse(SwipeNudge.visibleDuration);
      expect(nudge.isNudging.value, isFalse);
      expect(stops, 1);
      nudge.dispose();
    });
  });

  test('hareket azaltma hakkı tüketir fakat animasyon oynatmaz', () {
    final SwipeNudge nudge = SwipeNudge();
    addTearDown(nudge.dispose);
    nudge.setOnboardingOpen(true);
    nudge.setReducedMotion(true);

    expect(nudge.requestNudge(), isFalse);
    expect(nudge.consumed, isTrue);
    expect(nudge.isNudging.value, isFalse);
    expect(nudge.requestNudge(), isFalse);
  });

  test('gizli uygulama veya odaklı editör ipucunu başlamadan kapatır', () {
    fakeAsync((FakeAsync async) {
      final SwipeNudge nudge = SwipeNudge();
      nudge.setOnboardingOpen(true);
      nudge.requestNudge();
      nudge.setHidden(true);
      nudge.setHidden(false);
      nudge.setOnboardingOpen(false);
      async.elapse(SwipeNudge.startDelay);
      expect(nudge.isNudging.value, isFalse);

      nudge.setOnboardingOpen(true);
      nudge.requestNudge();
      nudge.setFocused(true);
      nudge.setOnboardingOpen(false);
      async.elapse(SwipeNudge.startDelay);
      expect(nudge.isNudging.value, isFalse);
      nudge.dispose();
    });
  });

  test('rehber kapanırken odak kaldırılırsa ipucu yine oynar', () {
    fakeAsync((FakeAsync async) {
      final SwipeNudge nudge = SwipeNudge();
      // Flutter besteci açılışta odaklı olabilir; rehber kapanırken odak
      // alınmazsa Vite'ta oynayan ipucu cihazda hiç başlamıyordu.
      nudge.setFocused(true);
      nudge.setOnboardingOpen(true);
      expect(nudge.requestNudge(), isTrue);
      nudge.setFocused(false);
      nudge.setOnboardingOpen(false);

      async.elapse(SwipeNudge.startDelay);
      expect(nudge.isNudging.value, isTrue);
      nudge.dispose();
    });
  });

  test('odak/kilit kalktığında bekleyen ipucu yeniden zamanlanır', () {
    fakeAsync((FakeAsync async) {
      final SwipeNudge nudge = SwipeNudge();
      nudge.setOnboardingOpen(true);
      nudge.requestNudge();
      nudge.setOnboardingOpen(false);
      nudge.setFocused(true);
      nudge.setLocked(true);
      async.elapse(SwipeNudge.startDelay);
      expect(nudge.isNudging.value, isFalse);

      nudge.setFocused(false);
      nudge.setLocked(false);
      async.elapse(SwipeNudge.startDelay);
      expect(nudge.isNudging.value, isTrue);
      nudge.dispose();
    });
  });

  test('pointer etkileşimi ipucunu kapatır; tekrar oynatmaz', () {
    fakeAsync((FakeAsync async) {
      final SwipeNudge nudge = SwipeNudge();
      nudge.setOnboardingOpen(true);
      nudge.requestNudge();
      nudge.setOnboardingOpen(false);
      async.elapse(SwipeNudge.startDelay);
      expect(nudge.isNudging.value, isTrue);

      nudge.onUserInteraction();
      expect(nudge.isNudging.value, isFalse);
      async.elapse(SwipeNudge.startDelay);
      expect(nudge.isNudging.value, isFalse);
      nudge.dispose();
    });
  });

  test(
    'aktif ipucu kilit, odak, gizlilik veya hareket değişiminde kapanır',
    () {
      fakeAsync((FakeAsync async) {
        for (final void Function(SwipeNudge n) cancel
            in <void Function(SwipeNudge)>[
              (SwipeNudge n) => n.setLocked(true),
              (SwipeNudge n) => n.setFocused(true),
              (SwipeNudge n) => n.setHidden(true),
              (SwipeNudge n) => n.setReducedMotion(true),
              (SwipeNudge n) => n.setView(dayView: false),
            ]) {
          final SwipeNudge nudge = SwipeNudge();
          nudge.setOnboardingOpen(true);
          nudge.requestNudge();
          nudge.setOnboardingOpen(false);
          async.elapse(SwipeNudge.startDelay);
          expect(nudge.isNudging.value, isTrue);
          cancel(nudge);
          expect(nudge.isNudging.value, isFalse);
          nudge.dispose();
        }
      });
    },
  );

  test('anahtar kareler Vite yüzdeleriyle uyumlu', () {
    expect(SwipeNudgeVisual.cardOffset(.14).dx, greaterThan(0));
    expect(SwipeNudgeVisual.cardOffset(.14).dy, 0);
    expect(SwipeNudgeVisual.cardOffset(.36).dx, lessThan(0));
    expect(SwipeNudgeVisual.cardOffset(.61).dy, lessThan(0));
    expect(SwipeNudgeVisual.cardOffset(.83).dy, greaterThan(0));
    expect(SwipeNudgeVisual.cardOffset(0).dx, 0);
    expect(SwipeNudgeVisual.cardOffset(1).dy, 0);

    expect(SwipeNudgeVisual.handOpacity(.12), greaterThan(0));
    expect(SwipeNudgeVisual.handOpacity(.5), 0);
    expect(SwipeNudgeVisual.futureReveal(.61), greaterThan(0));
    expect(SwipeNudgeVisual.pastReveal(.83), greaterThan(0));
    expect(SwipeNudgeVisual.futureReveal(.83), 0);
    expect(
      SwipeNudgeVisual.caption('tr', SwipeNudgeCaption.up),
      'Gelecek yıl, aynı tarih',
    );
    expect(
      SwipeNudgeVisual.caption('en', SwipeNudgeCaption.down),
      'Last year, same date',
    );

    // 7 dil + bölge kodu normalizasyonu ve bilinmeyen dil fallback'i.
    expect(
      SwipeNudgeVisual.caption('en-US', SwipeNudgeCaption.right),
      'Previous day',
    );
    expect(
      SwipeNudgeVisual.caption('de', SwipeNudgeCaption.left),
      'Nächster Tag',
    );
    expect(SwipeNudgeVisual.caption('ja', SwipeNudgeCaption.up), '来年も同じ日に');
    expect(SwipeNudgeVisual.caption('ko', SwipeNudgeCaption.down), '지난해, 같은 날');
    expect(SwipeNudgeVisual.caption('zh', SwipeNudgeCaption.right), '上一天');
    expect(
      SwipeNudgeVisual.caption('pt', SwipeNudgeCaption.left),
      'Próximo dia',
    );
    expect(
      SwipeNudgeVisual.caption('xx', SwipeNudgeCaption.up),
      'Gelecek yıl, aynı tarih',
    );
  });
}
