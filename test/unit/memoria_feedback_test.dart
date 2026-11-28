import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/utils/memoria_feedback.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    MemoriaFeedback.enabled = true;
    MemoriaFeedback.soundEnabled = false;
    MemoriaFeedback.nativeEnabled = false;
  });

  tearDown(() {
    MemoriaFeedback.enabled = true;
    MemoriaFeedback.soundEnabled = true;
    MemoriaFeedback.nativeEnabled = false;
  });

  test('FeedbackKind dört niyeti tek haptic sınıfına eşler', () {
    expect(FeedbackKind.tap.impact, HapticImpact.light);
    expect(FeedbackKind.commit.impact, HapticImpact.medium);
    expect(FeedbackKind.destructive.impact, HapticImpact.heavy);
    expect(FeedbackKind.nav.impact, HapticImpact.selection);
  });

  testWidgets('kind her niyet için bir darbe üretir, kapalıyken sessizdir', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    for (final FeedbackKind intent in FeedbackKind.values) {
      calls.clear();
      MemoriaFeedback.kind(intent);
      await tester.pumpAndSettle();
      expect(
        calls
            .where((MethodCall call) => call.method == 'HapticFeedback.vibrate')
            .length,
        1,
        reason: intent.name,
      );
    }

    calls.clear();
    MemoriaFeedback.enabled = false;
    MemoriaFeedback.kind(FeedbackKind.commit);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
  });
}
