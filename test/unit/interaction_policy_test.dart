import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/domain/services/interaction_policy.dart';

InteractionSnapshot snapshot({
  bool nudging = false,
  bool locked = false,
  bool navigatorCanPop = false,
  bool composerFocused = false,
  bool pickingImage = false,
  bool pendingImage = false,
  bool editingEntry = false,
  bool composerHasText = false,
}) => InteractionSnapshot(
  nudging: nudging,
  locked: locked,
  navigatorCanPop: navigatorCanPop,
  composerFocused: composerFocused,
  pickingImage: pickingImage,
  pendingImage: pendingImage,
  editingEntry: editingEntry,
  composerHasText: composerHasText,
);

void main() {
  group('InteractionPolicy.adBlocked', () {
    test('besteci odağı/metin/düzenleme tam kart reklamını engellemez', () {
      expect(
        InteractionPolicy.adBlocked(
          snapshot(
            composerFocused: true,
            composerHasText: true,
            pendingImage: true,
            editingEntry: true,
          ),
        ),
        isFalse,
      );
    });

    test('dosya seçimi sırasında reklam açılmaz', () {
      expect(InteractionPolicy.adBlocked(snapshot(pickingImage: true)), isTrue);
    });

    test('nudge, kilit veya açık modal reklamı engeller', () {
      expect(InteractionPolicy.adBlocked(snapshot(nudging: true)), isTrue);
      expect(InteractionPolicy.adBlocked(snapshot(locked: true)), isTrue);
      expect(
        InteractionPolicy.adBlocked(snapshot(navigatorCanPop: true)),
        isTrue,
      );
    });

    test('temiz ana ekranda reklam engeli yoktur', () {
      expect(InteractionPolicy.adBlocked(snapshot()), isFalse);
    });
  });

  group('InteractionPolicy.reviewBlocked', () {
    test('besteci etkileşimleri değerlendirme isteğini engeller', () {
      for (final InteractionSnapshot state in <InteractionSnapshot>[
        snapshot(composerFocused: true),
        snapshot(pickingImage: true),
        snapshot(pendingImage: true),
        snapshot(editingEntry: true),
        snapshot(composerHasText: true),
      ]) {
        expect(InteractionPolicy.reviewBlocked(state), isTrue);
      }
    });

    test('reklam engelleri değerlendirme isteğini de engeller', () {
      expect(InteractionPolicy.reviewBlocked(snapshot(nudging: true)), isTrue);
      expect(InteractionPolicy.reviewBlocked(snapshot(locked: true)), isTrue);
      expect(
        InteractionPolicy.reviewBlocked(snapshot(navigatorCanPop: true)),
        isTrue,
      );
    });

    test('temiz ana ekranda değerlendirme isteği gösterilebilir', () {
      expect(InteractionPolicy.reviewBlocked(snapshot()), isFalse);
    });
  });
}
