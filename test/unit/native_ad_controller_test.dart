import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/repositories/admob/ad_repository_context.dart';
import 'package:memoria_flutter/data/repositories/admob/native_ad_controller.dart';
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
  test('onay yokken native yükleme failed olayı yayınlar', () async {
    final AdRepositoryContext context = AdRepositoryContext(useTestIds: true);
    final AdMobNativeController controller = AdMobNativeController(
      context: context,
    );
    final List<AdNativeEvent> events = <AdNativeEvent>[];
    final subscription = context.nativeEventStream.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      context.closeNativeEvents();
    });

    await controller.load(
      placement: AdNativePlacement.homeNative,
      slotId: 'slot-1',
      style: _style,
    );

    expect(events, hasLength(1));
    expect(events.single.placement, AdNativePlacement.homeNative);
    expect(events.single.status, AdNativeStatus.failed);
    expect(events.single.slotId, 'slot-1');
    expect(events.single.error, 'consent required');
  });
}
