import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/presentation/widgets/composer_bar.dart';

void main() {
  testWidgets('composer metin ile ataş arasında 6px boşluk bırakır', (
    WidgetTester tester,
  ) async {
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
    final Rect attachment = tester.getRect(
      find.byKey(const Key('composer_attachment')),
    );
    final Rect dice = tester.getRect(find.byKey(const Key('composer_dice')));

    expect(
      attachment.left - input.right,
      greaterThanOrEqualTo(MemoriaGeometry.composerAttachmentGap),
      reason: 'Metin alanı ataş ikonuna yapışmamalı.',
    );
    expect(
      dice.left,
      closeTo(MemoriaGeometry.composerHorizontalPadding, 1.0),
      reason:
          'Dış yatay padding tek doğruluk kaynağından gelmeli; '
          '1px tolerans daire borderındandır.',
    );
  });

  testWidgets('composer grows above the keyboard and retains a failed draft', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });

    String? attempted;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ComposerBar(
                tokens: AppThemes.midnight,
                keyboardVisible: MediaQuery.viewInsetsOf(context).bottom > 0,
                onSave: (text) async {
                  attempted = text;
                  return false;
                },
              ),
            ),
          ),
        ),
      ),
    );
    const inputKey = Key('composer_input');
    const sendKey = Key('composer_send');
    final Finder input = find.byKey(inputKey);
    final Finder send = find.byKey(sendKey);
    expect(tester.widget<IconButton>(send).onPressed, isNull);
    final double initialHeight = tester.getSize(input).height;

    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    const draft = 'First line\nSecond line\nThird line\nFourth line';
    await tester.enterText(input, draft);
    await tester.pumpAndSettle();

    expect(tester.getSize(input).height, greaterThan(initialHeight));
    expect(tester.widget<TextField>(input).maxLines, 3);
    expect(tester.getBottomRight(send).dy, lessThanOrEqualTo(370));
    await tester.tap(send);
    await tester.pumpAndSettle();

    expect(attempted, draft);
    expect(tester.widget<TextField>(input).controller!.text, draft);
  });

  testWidgets('zar çok satırlı notta kapsülün altına yaslanır', (
    WidgetTester tester,
  ) async {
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
              autoFocus: false,
            ),
          ),
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('composer_input')),
      'Birinci satır\nİkinci satır\nÜçüncü satır\nDördüncü satır',
    );
    await tester.pumpAndSettle();

    final Rect capsule = tester.getRect(
      find.byKey(const Key('composer_capsule')),
    );
    final Rect dice = tester.getRect(find.byKey(const Key('composer_dice')));
    expect(capsule.height, greaterThan(56));
    expect(dice.bottom, closeTo(capsule.bottom, 1.0));
  });
}
