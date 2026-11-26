import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/presentation/modals/timeline_modal.dart';

import '../helpers/faz3_app.dart';

void main() {
  testWidgets('özet akışı geçiş reklamı göstermez', (
    WidgetTester tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);

    final bundle = buildFaz3App();
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('deck_timeline_toggle')));
    await tester.pumpAndSettle();

    expect(find.byType(TimelineModal), findsOneWidget);
    // Özet akışındaki tek reklam modal içindeki native banner'dır.
    expect(bundle.ads.interstitialShows, 0);
  });
}
