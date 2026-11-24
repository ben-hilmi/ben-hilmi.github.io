import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// ignore: implementation_imports
import 'package:google_mobile_ads/src/ad_instance_manager.dart' as gma;

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/data/repositories/admob/ad_repository_context.dart';
import 'package:memoria_flutter/data/repositories/admob/native_ad_controller.dart';
import 'package:memoria_flutter/data/repositories/admob/ad_repository_ids.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MethodChannel channel;
  late List<MethodCall> calls;
  late Future<dynamic> Function(MethodCall call) respond;

  setUp(() {
    calls = <MethodCall>[];
    respond = (MethodCall call) async => null;
    channel = gma.instanceManager.channel;
    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (MethodCall call) async {
      calls.add(call);
      return respond(call);
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  });

  AdRepositoryContext consentedContext() =>
      AdRepositoryContext(useTestIds: true)..consentChecked = true;

  StreamSubscription<AdNativeEvent> listen(
    AdRepositoryContext context,
    List<AdNativeEvent> events,
  ) {
    final StreamSubscription<AdNativeEvent> subscription = context
        .nativeEventStream
        .listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      context.closeNativeEvents();
    });
    return subscription;
  }

  Future<NativeAd> loadedAd(AdMobNativeController controller) async {
    await controller.load(
      placement: AdNativePlacement.homeNative,
      slotId: 'slot-1',
      style: _style,
    );
    final int adId =
        calls
                .where((MethodCall call) => call.method == 'loadNativeAd')
                .last
                .arguments['adId']
            as int;
    return gma.instanceManager.adFor(adId)! as NativeAd;
  }

  int loadCalls() =>
      calls.where((MethodCall call) => call.method == 'loadNativeAd').length;

  test(
    'onaylı yükleme hazır olayı, önbellek süresi ve slotu yönetir',
    () async {
      final AdRepositoryContext context = consentedContext();
      final AdMobNativeController controller = AdMobNativeController(
        context: context,
      );
      final List<AdNativeEvent> events = <AdNativeEvent>[];
      listen(context, events);
      addTearDown(() {
        controller.cancelRetryTimers();
        controller.disposeAds();
      });

      final NativeAd ad = await loadedAd(controller);
      expect(calls.single.method, 'loadNativeAd');
      expect(calls.single.arguments['factoryId'], kMemoriaNativeAdFactory);
      expect(calls.single.arguments['customOptions'], equals(_style.toMap()));

      ad.listener.onAdLoaded!(ad);
      await Future<void>.value();

      expect(events, hasLength(1));
      expect(events.single.status, AdNativeStatus.ready);
      expect(events.single.expiresAt, isNotNull);
      expect(
        events.single.expiresAt!.difference(DateTime.now()).inMinutes,
        allOf(
          greaterThanOrEqualTo(AppConstants.nativeCacheExpiry.inMinutes - 1),
          lessThanOrEqualTo(AppConstants.nativeCacheExpiry.inMinutes),
        ),
      );
      expect(controller.isReady(AdNativePlacement.homeNative), isTrue);
      expect(controller.readyUntil(AdNativePlacement.homeNative), isNotNull);
      expect(
        controller.acquireView(AdNativePlacement.homeNative, 'slot-1'),
        isNotNull,
      );
      controller.releaseView(AdNativePlacement.homeNative, 'slot-2');
      controller.releaseView(AdNativePlacement.homeNative, 'slot-1');

      ad.listener.onAdImpression!(ad);
      await Future<void>.value();
      expect(events.last.gesture, AdNativeGesture.presented);

      await controller.load(
        placement: AdNativePlacement.homeNative,
        slotId: 'slot-2',
        style: _style,
      );
      expect(loadCalls(), 1);
    },
  );

  test('yükleme hatası olay yayınlar, retry planlar ve iptalde durur', () {
    late AdRepositoryContext context;
    late AdMobNativeController controller;
    final List<AdNativeEvent> events = <AdNativeEvent>[];

    fakeAsync((FakeAsync async) {
      context = consentedContext();
      controller = AdMobNativeController(context: context);
      listen(context, events);

      unawaited(
        controller.load(
          placement: AdNativePlacement.homeNative,
          slotId: 'slot-1',
          style: _style,
        ),
      );
      async.flushMicrotasks();
      final NativeAd ad =
          gma.instanceManager.adFor(calls.single.arguments['adId'] as int)!
              as NativeAd;
      // ignore: invalid_use_of_protected_member
      ad.listener.onAdFailedToLoad!(ad, LoadAdError(1, 'test', 'boom', null));
      async.flushMicrotasks();

      expect(events.single.status, AdNativeStatus.failed);
      expect(events.single.error, 'boom');
      expect(controller.isReady(AdNativePlacement.homeNative), isFalse);

      async.elapse(const Duration(seconds: 5));
      async.flushMicrotasks();
      expect(loadCalls(), 2);

      controller.cancelRetryTimers();
      async.elapse(const Duration(seconds: 30));
      async.flushMicrotasks();
      expect(loadCalls(), 2);
    });

    addTearDown(() {
      controller.cancelRetryTimers();
      controller.disposeAds();
    });
  });

  test('15 saniye yanıt gelmezse timeout olayı ve retry tetiklenir', () {
    late AdRepositoryContext context;
    late AdMobNativeController controller;
    final List<AdNativeEvent> events = <AdNativeEvent>[];
    final Completer<void> pending = Completer<void>();
    respond = (MethodCall call) => pending.future;

    fakeAsync((FakeAsync async) {
      context = consentedContext();
      controller = AdMobNativeController(context: context);
      listen(context, events);

      unawaited(
        controller.load(
          placement: AdNativePlacement.homeNative,
          slotId: 'slot-1',
          style: _style,
        ),
      );
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 15));
      async.flushMicrotasks();

      expect(events.single.error, 'load timeout');
      expect(loadCalls(), 1);
      async.elapse(const Duration(seconds: 5));
      async.flushMicrotasks();
      expect(loadCalls(), 2);
    });

    pending.complete();
    addTearDown(() {
      controller.cancelRetryTimers();
      controller.disposeAds();
    });
  });

  test('onay geri çekilince geciken reklam hazır olayına dönüşmez', () async {
    final AdRepositoryContext context = consentedContext();
    final AdMobNativeController controller = AdMobNativeController(
      context: context,
    );
    final List<AdNativeEvent> events = <AdNativeEvent>[];
    listen(context, events);
    addTearDown(() {
      controller.cancelRetryTimers();
      controller.disposeAds();
    });

    final NativeAd ad = await loadedAd(controller);
    context.consentChecked = false;
    ad.listener.onAdLoaded!(ad);
    await Future<void>.value();

    expect(events, isEmpty);
    expect(controller.isReady(AdNativePlacement.homeNative), isFalse);
    expect(
      controller.acquireView(AdNativePlacement.homeNative, 'slot-1'),
      isNull,
    );
  });

  test('onay geri çekimi önbelleği ve açık slotları temizler', () async {
    final AdRepositoryContext context = consentedContext();
    final AdMobNativeController controller = AdMobNativeController(
      context: context,
    );
    final List<AdNativeEvent> events = <AdNativeEvent>[];
    listen(context, events);
    addTearDown(() {
      controller.cancelRetryTimers();
      controller.disposeAds();
    });

    final NativeAd ad = await loadedAd(controller);
    ad.listener.onAdLoaded!(ad);
    await Future<void>.value();
    expect(
      controller.acquireView(AdNativePlacement.homeNative, 'open-slot'),
      isNotNull,
    );

    controller.clearAdsAndEmitWithdrawal();
    await Future<void>.value();

    expect(controller.isReady(AdNativePlacement.homeNative), isFalse);
    expect(events.last.status, AdNativeStatus.failed);
    expect(events.last.error, 'consent withdrawn');
    expect(events.last.slotId, 'open-slot');
    expect(
      controller.acquireView(AdNativePlacement.homeNative, 'slot-1'),
      isNull,
    );
    expect(() => controller.disposeAds(), returnsNormally);
  });

  test('dispose sonrası yükleme sessizce dönüşür', () async {
    final AdRepositoryContext context = consentedContext();
    final AdMobNativeController controller = AdMobNativeController(
      context: context,
    );
    final List<AdNativeEvent> events = <AdNativeEvent>[];
    listen(context, events);
    context.markDisposed();

    await controller.load(
      placement: AdNativePlacement.homeNative,
      slotId: 'slot-1',
      style: _style,
    );

    expect(loadCalls(), 0);
    expect(events, isEmpty);
  });
}
