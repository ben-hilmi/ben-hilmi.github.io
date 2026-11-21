import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/domain/entities/ad_native.dart';
import 'package:memoria_flutter/domain/services/full_card_ad_flow.dart';
import 'package:memoria_flutter/presentation/widgets/full_card_native_ad.dart';

class _TestAdNativeView implements AdNativeView {
  const _TestAdNativeView();

  @override
  Widget build({Key? key, required double width, required double height}) =>
      SizedBox.shrink(key: key);

  @override
  void dispose() {}
}

void _onGesture({
  required String id,
  required String action,
  String? direction,
  double progress = 0,
  bool finish = false,
  int duration = 0,
  bool settled = false,
}) {}

/// Tam kart reklam kapatma düğmesinin yerelleştirilmiş etiket testi.
void main() {
  Future<void> pumpAd(WidgetTester tester, {String? closeLabel}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: <Widget>[
              FullCardNativeAd(
                flow: const FullCardAdFlowState(
                  slotId: 'slot',
                  fromKey: '2026-11-19',
                  toKey: '2026-11-20',
                  direction: 'left',
                  active: true,
                ),
                view: const _TestAdNativeView(),
                tokens: AppThemes.midnight,
                onGesture: _onGesture,
                closeLabel: closeLabel,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
  }

  bool hasCloseSemantics(WidgetTester tester, String label) => tester
      .widgetList<Semantics>(
        find.descendant(
          of: find.byType(FullCardNativeAd),
          matching: find.byType(Semantics),
        ),
      )
      .any((Semantics node) => node.properties.label == label);

  testWidgets(
    'closeLabel Semantics.label ve IconButton.tooltip olarak kullanılır',
    (WidgetTester tester) async {
      await pumpAd(tester, closeLabel: 'Schließen');

      final IconButton button = tester.widget<IconButton>(
        find.byKey(const Key('full_card_ad_close')),
      );
      expect(button.tooltip, 'Schließen');
      expect(hasCloseSemantics(tester, 'Schließen'), isTrue);
    },
  );

  testWidgets('closeLabel yoksa varsayılan Türkçe etiket kullanılır', (
    WidgetTester tester,
  ) async {
    await pumpAd(tester);

    final IconButton button = tester.widget<IconButton>(
      find.byKey(const Key('full_card_ad_close')),
    );
    expect(button.tooltip, AppStrings.tr.close);
    expect(hasCloseSemantics(tester, AppStrings.tr.close), isTrue);
  });
}
