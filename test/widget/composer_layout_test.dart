import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/presentation/widgets/composer_bar.dart';

void main() {
  testWidgets('composer metin ile ataş arasında 6px boşluk bırakır',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ComposerBar(
              tokens: AppThemes.midnight,
              onSubmit: (_) {},
              onAttachment: () {},
              autoFocus: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final Rect input = tester.getRect(find.byKey(const Key('composer_input')));
    final Rect attachment =
        tester.getRect(find.byKey(const Key('composer_attachment')));
    final Rect dice = tester.getRect(find.byKey(const Key('composer_dice')));

    expect(
      attachment.left - input.right,
      greaterThanOrEqualTo(MemoriaGeometry.composerAttachmentGap),
      reason: 'Metin alanı ataş ikonuna yapışmamalı.',
    );
    expect(
      dice.left,
      closeTo(MemoriaGeometry.composerHorizontalPadding, 1.0),
      reason: 'Dış yatay padding tek doğruluk kaynağından gelmeli; '
          '1px tolerans daire borderındandır.',
    );
  });
}
