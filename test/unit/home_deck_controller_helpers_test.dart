import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/presentation/controllers/home/home_deck_ad_invalidator.dart';
import 'package:memoria_flutter/presentation/utils/home_ad_style.dart';
import 'package:memoria_flutter/presentation/utils/home_deck_layout.dart';

void main() {
  group('HomeDeck saf yardımcıları', () {
    test('düzen hesapları iki panel ve tek panel için sabit', () {
      expect(
        HomeDeckLayout.cardWidth(1000, true),
        560,
        reason: 'geniş panel üst sınırı',
      );
      expect(
        HomeDeckLayout.cardWidth(500, true),
        450,
        reason: 'geniş panel yüzdesi',
      );
      expect(
        HomeDeckLayout.cardWidth(500, false),
        MemoriaGeometry.cardWidth(500),
      );
    });

    test('yıl sonekleri ve tarih etiketi dil seçimine göre', () {
      expect(HomeDeckLayout.yearSuffix('ja'), '年');
      expect(HomeDeckLayout.yearSuffix('zh'), '年');
      expect(HomeDeckLayout.yearSuffix('ko'), '년');
      expect(HomeDeckLayout.yearSuffix('tr'), '');

      final String label = HomeDeckLayout.yearDateLabel(
        DateTime(2026, 11, 24),
        'tr',
      );
      expect(label, contains('24'));
      expect(label, contains('Kasım'));
    });

    test('reklam stili tema ve dile göre üretilir', () {
      final style = HomeDeckAdStyle.fromTokens(
        AppThemes.midnight,
        const AppStrings('tr'),
      );
      expect(style.background, AppThemes.midnight.cardBg.toARGB32());
      expect(style.sponsored, const AppStrings('tr').sponsoredContentLabel);
      expect(style.dismissLabel, const AppStrings('tr').close);
    });
  });

  group('AdBlockedInvalidator', () {
    test('aynı karede birden fazla istek tek flush üretir', () {
      final List<VoidCallback> frame = <VoidCallback>[];
      int flushes = 0;
      final AdBlockedInvalidator invalidator = AdBlockedInvalidator(
        addPostFrameCallback: frame.add,
        isActive: () => true,
        flush: () => flushes++,
      );

      invalidator.markDirty();
      invalidator.markDirty();
      expect(frame, hasLength(1));
      expect(flushes, 0);

      frame.first();
      expect(flushes, 1);

      invalidator.markDirty();
      frame.last();
      expect(flushes, 2);
    });

    test('pasif veya dispose edilmiş durumda flush yapmaz', () {
      int flushes = 0;

      // Pasif karede dirty korunur; state zaten mounted değilse yeni kare
      // planlanması anlamsızdır.
      final List<VoidCallback> inactiveFrames = <VoidCallback>[];
      final AdBlockedInvalidator inactive = AdBlockedInvalidator(
        addPostFrameCallback: inactiveFrames.add,
        isActive: () => false,
        flush: () => flushes++,
      );
      inactive.markDirty();
      inactiveFrames.single();
      expect(flushes, 0);
      inactive.markDirty();
      expect(inactiveFrames, hasLength(1));

      // Dispose sonrası kuyrukta kalan callback flush yapmaz, yeni istek
      // da kuyruğa eklenmez.
      final List<VoidCallback> disposedFrames = <VoidCallback>[];
      final AdBlockedInvalidator disposed = AdBlockedInvalidator(
        addPostFrameCallback: disposedFrames.add,
        isActive: () => true,
        flush: () => flushes++,
      );
      disposed.markDirty();
      disposed.dispose();
      disposedFrames.single();
      expect(flushes, 0);
      disposed.markDirty();
      expect(disposedFrames, hasLength(1));
    });
  });
}
