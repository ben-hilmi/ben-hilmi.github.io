import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/memoria_geometry.dart';
import 'package:memoria_flutter/presentation/widgets/storage_error_notice.dart';

/// Geçerli 1x1 GIF; lightbox'ın geçerli veri yolunu test eder.
const String _validImage = 'R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==';

Widget _noticeHost({
  required Widget child,
  VoidCallback? onRetry,
  VoidCallback? onRecovery,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Stack(
        children: <Widget>[
          child,
          StorageErrorNotice(
            backgroundColor: const Color(0xFF222222),
            textColor: const Color(0xFFFFFFFF),
            buttonColor: const Color(0xFF88CCAA),
            shadowColor: const Color(0x55000000),
            message: 'Kayıt yazılamadı',
            retryLabel: 'Tekrar dene',
            onRetry: onRetry ?? () {},
            recoveryLabel: onRecovery == null ? null : 'Yedeği geri yükle',
            onRecovery: onRecovery,
          ),
        ],
      ),
    ),
  );
}

void main() {
  testWidgets(
    'hata bildirimi genişliği sınırlandırır ve tekrar dene çalıştırır',
    (WidgetTester tester) async {
      int retries = 0;
      await tester.pumpWidget(
        _noticeHost(child: const SizedBox.expand(), onRetry: () => retries++),
      );

      expect(find.text('Kayıt yazılamadı'), findsOneWidget);
      expect(find.byKey(const Key('storage_error_retry')), findsOneWidget);
      expect(find.text('Yedeği geri yükle'), findsNothing);

      final double width = tester
          .getRect(find.byKey(const Key('storage_error_notice')))
          .width;
      final double expected =
          tester.view.physicalSize.width /
                  tester.view.devicePixelRatio *
                  MemoriaGeometry.noticeWidthFraction <
              MemoriaGeometry.noticeMaxWidth
          ? tester.view.physicalSize.width /
                tester.view.devicePixelRatio *
                MemoriaGeometry.noticeWidthFraction
          : MemoriaGeometry.noticeMaxWidth;
      expect(width, expected);

      await tester.tap(find.byKey(const Key('storage_error_retry')));
      expect(retries, 1);
    },
  );

  testWidgets('kurtarma seçeneği yalnızca geri çağrı verildiğinde görünür', (
    WidgetTester tester,
  ) async {
    int recoveries = 0;
    await tester.pumpWidget(
      _noticeHost(
        child: const SizedBox.expand(),
        onRecovery: () => recoveries++,
      ),
    );

    expect(find.text('Yedeği geri yükle'), findsOneWidget);
    await tester.tap(find.text('Yedeği geri yükle'));
    expect(recoveries, 1);
  });

  testWidgets('lightbox görüntüyü gösterir, çift dokunma zoomlar ve kapatır', (
    WidgetTester tester,
  ) async {
    int closes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ImageLightbox(data: _validImage, onClose: () => closes++),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('image_lightbox')), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    final InteractiveViewer viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(viewer.transformationController!.value.isIdentity(), isTrue);

    final GestureDetector detector = tester.widget<GestureDetector>(
      find.byKey(const Key('image_lightbox')),
    );
    detector.onDoubleTap!.call();
    await tester.pumpAndSettle();
    expect(viewer.transformationController!.value.isIdentity(), isFalse);

    // İkinci çift dokunma zoom'u sıfırlar.
    detector.onDoubleTap!.call();
    await tester.pumpAndSettle();
    expect(viewer.transformationController!.value.isIdentity(), isTrue);

    await tester.tap(find.byKey(const Key('image_lightbox_close')));
    expect(closes, greaterThanOrEqualTo(1));
  });

  testWidgets('lightbox geçersiz veride bozuk görüntü simgesi gösterir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ImageLightbox(data: '%%%', onClose: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('showImageLightbox rota kapanınca overlay girdisini kaldırır', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) => TextButton(
            key: const Key('open_lightbox'),
            onPressed: () => showImageLightbox(context, _validImage),
            child: const Text('Aç'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_lightbox')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('image_lightbox')), findsOneWidget);

    // Üst rota kapanınca status listener overlay'i temizlemeli.
    tester
        .element(find.byKey(const Key('open_lightbox')))
        .findAncestorStateOfType<NavigatorState>()!
        .pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('image_lightbox')), findsNothing);
  });
}
