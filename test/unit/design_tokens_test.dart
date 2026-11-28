// P1/L1/L2/L10 — tasarım vakfı tek ailede toplanmalı.
// Eski `MemoriaGeometry` sabitleri bu tokenların alias'ıdır; kopyalanan
// sayılar yeniden ayrışırsa golden'lar ve ritim sessizce bozulur.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/design_tokens.dart';
import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/utils/motion.dart';

void main() {
  group('boşluk ve köşe aileleri', () {
    test('4dp grid ve üç köşe hiyerarşisi', () {
      expect(
        <double>[
          MemoriaSpacing.xs,
          MemoriaSpacing.sm,
          MemoriaSpacing.md,
          MemoriaSpacing.lg,
          MemoriaSpacing.xl,
        ],
        <double>[4, 8, 16, 24, 32],
      );
      expect(MemoriaRadius.chip < MemoriaRadius.control, isTrue);
      expect(MemoriaRadius.control < MemoriaRadius.card, isTrue);
      expect(MemoriaRadius.modal, lessThan(MemoriaRadius.card));

      expect(MemoriaGeometry.cardRadius, MemoriaRadius.card);
      expect(MemoriaGeometry.navRadius, MemoriaRadius.control);
      expect(MemoriaGeometry.modalRadius, MemoriaRadius.modal);
    });
  });

  group('derinlik ailesi', () {
    test('blur/offset çiftleri eski gölge sabitleriyle aynı', () {
      expect(MemoriaGeometry.shadowBlurSm, MemoriaElevation.subtleBlur);
      expect(MemoriaGeometry.shadowOffsetSm, MemoriaElevation.subtleOffset);
      expect(MemoriaGeometry.shadowBlurMd, MemoriaElevation.raisedBlur);
      expect(MemoriaGeometry.shadowOffsetMd, MemoriaElevation.raisedOffset);
      expect(MemoriaGeometry.shadowBlurLg, MemoriaElevation.focusedBlur);
      expect(MemoriaGeometry.shadowOffsetLg, MemoriaElevation.focusedOffset);
      expect(MemoriaGeometry.shadowBlurDialog, MemoriaElevation.overlayBlur);
      expect(
        MemoriaGeometry.shadowOffsetDialog,
        MemoriaElevation.overlayOffset,
      );

      const Color shade = Color(0xFF000000);
      expect(
        MemoriaElevation.raised(shade).blurRadius,
        MemoriaElevation.raisedBlur,
      );
      expect(
        MemoriaElevation.raised(shade, focused: true).blurRadius,
        MemoriaElevation.focusedBlur,
      );
      expect(
        MemoriaElevation.overlay(shade).offset.dy,
        MemoriaElevation.overlayOffset,
      );
    });
  });

  group('hareket ailesi', () {
    test('üç süre ve tek curve', () {
      expect(MemoriaMotion.quick, const Duration(milliseconds: 120));
      expect(MemoriaMotion.standard, const Duration(milliseconds: 220));
      expect(MemoriaMotion.deliberate, const Duration(milliseconds: 400));
      expect(smoothOutCurve, MemoriaMotion.curve);
      expect(MemoriaGeometry.cardTransition, MemoriaMotion.deliberate);
      expect(MemoriaGeometry.modalIn, MemoriaMotion.standard);
      expect(MemoriaGeometry.ghostTransition, MemoriaMotion.standard);
    });
  });
}
