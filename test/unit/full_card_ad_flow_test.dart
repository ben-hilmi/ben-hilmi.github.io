import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/repositories/ad_repository_impl.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';
import 'package:memoria_flutter/domain/services/full_card_ad_diagnostics.dart';
import 'package:memoria_flutter/domain/services/full_card_ad_flow.dart';

const AdNativeStyle _style = AdNativeStyle(
  background: 0xFFFFFFFF,
  surface: 0xFFF7F7F7,
  textPrimary: 0xFF111111,
  textSecondary: 0xFF777777,
  accent: 0xFF557766,
  accentSoft: 0xFFE8F0EA,
  border: 0xFFDDDDDD,
  sponsored: 'Sponsored',
  dismissLabel: 'Kapat',
);

class _Fixture {
  _Fixture() {
    prefs = InMemoryPreferencesStore(<String, String>{
      // Eski kullanıcı: 24 saatlik kurulum nezaketi zaten dolmuş.
      'memoria_last_ad_shown': '1',
      AppConstants.prefFullCardCadence:
          '{"version":2,"day":"2026-11-19","visited":["2026-11-19","2026-11-18","2026-11-17","2026-11-16","2026-11-15"],"progress":5,"hasShown":false}',
    });
    ads = FakeAdRepository(nativeReady: true);
    commits = <Map<String, String>>[];
    flow = FullCardAdFlow(
      preferences: prefs,
      ads: ads,
      diagnostics: FullCardAdDiagnostics(prefs),
      onCommit: (String key, String axis) =>
          commits.add(<String, String>{'key': key, 'axis': axis}),
      isAndroid: true,
      localDay: () => '2026-11-19',
    );
  }

  late InMemoryPreferencesStore prefs;
  late FakeAdRepository ads;
  late List<Map<String, String>> commits;
  late FullCardAdFlow flow;

  Future<void> init() =>
      flow.initialize(currentDateKey: '2026-11-19', style: _style);
}

void main() {
  late _Fixture f;

  setUp(() => f = _Fixture());
  tearDown(() => f.flow.dispose());

  test(
    'kadans hazırken yatay gezinme reklamı açar ve tarihi hemen işlemez',
    () async {
      await f.init();
      expect(f.flow.gateArmed, isTrue);

      final bool intercepted = await f.flow.beforeNavigate(
        axis: 'horizontal',
        direction: 'left',
        fromKey: '2026-11-19',
        toKey: '2026-11-20',
      );

      expect(intercepted, isTrue);
      expect(f.flow.state.value?.active, isTrue);
      expect(f.flow.state.value?.fromKey, '2026-11-19');
      expect(f.flow.state.value?.toKey, '2026-11-20');
      expect(f.commits, isEmpty);
    },
  );

  test('aynı karede gelen ikinci gezinme reklamı yeniden açmaz', () async {
    await f.init();
    expect(f.flow.gateArmed, isTrue);

    final List<Future<bool>> pending = <Future<bool>>[
      f.flow.beforeNavigate(
        axis: 'horizontal',
        direction: 'left',
        fromKey: '2026-11-19',
        toKey: '2026-11-20',
      ),
      f.flow.beforeNavigate(
        axis: 'horizontal',
        direction: 'left',
        fromKey: '2026-11-19',
        toKey: '2026-11-20',
      ),
    ];
    final List<bool> results = await Future.wait<bool>(pending);

    expect(results, <bool>[true, false]);
    expect(f.flow.active, isTrue);
    expect(f.flow.state.value?.toKey, '2026-11-20');
    expect(f.commits, isEmpty);
  });

  test('reklam kapatılınca tarih ve yatay ziyaret işlenir', () async {
    await f.init();
    await f.flow.beforeNavigate(
      axis: 'horizontal',
      direction: 'left',
      fromKey: '2026-11-19',
      toKey: '2026-11-20',
    );
    f.ads.emitPresentation(AdNativePlacement.homeNative, f.flow.slotId);
    await Future<void>.delayed(Duration.zero);

    await f.flow.close(direction: 'forward', commit: true);

    expect(f.commits, hasLength(1));
    expect(f.commits.first['key'], '2026-11-20');
    expect(f.commits.first['axis'], 'horizontal');
    expect(f.flow.state.value, isNull);
    final String? cadence = await f.prefs.read(
      AppConstants.prefFullCardCadence,
    );
    expect(cadence, contains('"hasShown":true'));
  });

  test('ters yönde kapatma başlangıç tarihine döner', () async {
    await f.init();
    await f.flow.beforeNavigate(
      axis: 'horizontal',
      direction: 'left',
      fromKey: '2026-11-19',
      toKey: '2026-11-20',
    );

    await f.flow.close(direction: 'right', commit: true);

    expect(f.commits.single['key'], '2026-11-19');
  });

  test('yukarı kapatma bir sonraki yıla geçer', () async {
    await f.init();
    await f.flow.beforeNavigate(
      axis: 'horizontal',
      direction: 'left',
      fromKey: '2026-11-19',
      toKey: '2026-11-20',
    );

    await f.flow.close(direction: 'up', commit: true);

    expect(f.commits.single['key'], '2027-11-19');
    expect(f.commits.single['axis'], 'vertical');
  });

  test('kilit/modal gibi engeller açık reklamı işlemeden kapatır', () async {
    await f.init();
    await f.flow.beforeNavigate(
      axis: 'horizontal',
      direction: 'left',
      fromKey: '2026-11-19',
      toKey: '2026-11-20',
    );

    f.flow.setBlocked(true);
    await Future<void>.delayed(Duration.zero);

    expect(f.flow.active, isFalse);
    expect(f.commits, isEmpty);
  });

  test('sunum yalnızca açılan yuva için kadansı ilerletir', () async {
    await f.init();
    await f.flow.beforeNavigate(
      axis: 'horizontal',
      direction: 'left',
      fromKey: '2026-11-19',
      toKey: '2026-11-20',
    );
    final String slot = f.flow.slotId;
    f.ads.emitPresentation(AdNativePlacement.homeNative, 'baska-yuva');
    await Future<void>.delayed(Duration.zero);
    final String? before = await f.prefs.read(AppConstants.prefFullCardCadence);
    expect(before, isNot(contains('"hasShown":true')));

    f.ads.emitPresentation(AdNativePlacement.homeNative, slot);
    await Future<void>.delayed(Duration.zero);
    final String? after = await f.prefs.read(AppConstants.prefFullCardCadence);
    expect(after, contains('"hasShown":true'));
  });

  test('engel durumuyken yerel reklam ön yüklemesi durmaz', () {
    final InMemoryPreferencesStore
    prefs = InMemoryPreferencesStore(<String, String>{
      'memoria_last_ad_shown': '1',
      AppConstants.prefFullCardCadence:
          '{"version":2,"day":"2026-11-19","visited":["2026-11-19","2026-11-18","2026-11-17","2026-11-16","2026-11-15"],"progress":5,"hasShown":false}',
    });
    final FakeAdRepository ads = FakeAdRepository(nativeReady: false);
    final FullCardAdFlow flow = FullCardAdFlow(
      preferences: prefs,
      ads: ads,
      diagnostics: FullCardAdDiagnostics(prefs),
      onCommit: (String key, String axis) {},
      isAndroid: true,
      localDay: () => '2026-11-19',
    );
    addTearDown(flow.dispose);

    // Besteci açılışta odaklı olduğundan gerçek cihazda engel true geliyordu.
    flow.setBlocked(true);
    fakeAsync((FakeAsync async) {
      unawaited(flow.initialize(currentDateKey: '2026-11-19', style: _style));
      async.flushMicrotasks();
      expect(ads.nativeLoads, 0);
      async.elapse(AppConstants.nativeWarmup);
      async.flushMicrotasks();
      expect(ads.nativeLoads, 1);
    });
    // Hazır reklam olsa bile engel varken gezinme yakalanmaz.
    expect(flow.gateArmed, isFalse);
  });

  test('dispose sonrası geciken geriçağrılar notifierlara yazmaz', () async {
    await f.init();
    await f.flow.beforeNavigate(
      axis: 'horizontal',
      direction: 'left',
      fromKey: '2026-11-19',
      toKey: '2026-11-20',
    );
    f.flow.dispose();

    // Tema durumu değişimi ana ekranı yeniden kurarken bekleyen reklam
    // zamanlayıcıları/akışları hâlâ çalışabiliyor; bunların hiçbiri
    // dispose edilmiş ValueNotifier'lara yazmamalı.
    expect(() => f.flow.setBlocked(true), returnsNormally);
    expect(() => f.flow.refreshDate('2026-11-20'), returnsNormally);
    expect(
      () => f.flow.onGesture(id: f.flow.slotId, action: 'presented'),
      returnsNormally,
    );
    expect(
      () => f.flow.onGesture(
        id: f.flow.slotId,
        action: 'dismiss',
        direction: 'forward',
      ),
      returnsNormally,
    );
    expect(
      () => f.flow.close(direction: 'forward', commit: true),
      returnsNormally,
    );
    expect(
      await f.flow.beforeNavigate(
        axis: 'horizontal',
        direction: 'left',
        fromKey: '2026-11-20',
        toKey: '2026-11-21',
      ),
      isFalse,
    );
    expect(f.commits, isEmpty);
  });
}
