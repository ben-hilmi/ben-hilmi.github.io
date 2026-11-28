import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/domain/services/review_prompt.dart';
import 'package:memoria_flutter/presentation/modals/review_modal.dart';

/// Vite `ReviewModal.jsx` + `useReviewPrompt.js` davranış testleri.
void main() {
  const AppStrings tr = AppStrings('tr');

  Future<void> pumpModal(
    WidgetTester tester, {
    required InMemoryPreferencesStore prefs,
    required List<Uri> launched,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => ElevatedButton(
              key: const Key('open_review'),
              onPressed: () => showReviewModal(
                context: context,
                tokens: AppThemes.midnight,
                strings: tr,
                prefs: prefs,
                launcher: (Uri url) async {
                  launched.add(url);
                  return true;
                },
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open_review')));
    await tester.pumpAndSettle();
  }

  testWidgets('başlık, açıklama ve iki buton gösterilir', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final List<Uri> launched = <Uri>[];
    await pumpModal(tester, prefs: prefs, launched: launched);

    expect(find.text(tr.reviewTitle), findsOneWidget);
    expect(find.text(tr.reviewDesc), findsOneWidget);
    expect(find.text(tr.reviewAccept), findsOneWidget);
    expect(find.text(tr.reviewDecline), findsOneWidget);
    expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
  });

  testWidgets('kabul durumu işaretler ve Play Store adresini açar', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final List<Uri> launched = <Uri>[];
    await pumpModal(tester, prefs: prefs, launched: launched);

    await tester.tap(find.text(tr.reviewAccept));
    await tester.pumpAndSettle();

    expect(
      ReviewState.fromRaw(await prefs.read(ReviewPrompt.storageKey)).done,
      isTrue,
    );
    expect(launched, <Uri>[Uri.parse(ReviewPrompt.playStoreUrl)]);
    expect(find.text(tr.reviewTitle), findsNothing);
  });

  testWidgets('ret durumu işaretler fakat mağaza adresini açmaz', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final List<Uri> launched = <Uri>[];
    await pumpModal(tester, prefs: prefs, launched: launched);

    await tester.tap(find.text(tr.reviewDecline));
    await tester.pumpAndSettle();

    expect(
      ReviewState.fromRaw(await prefs.read(ReviewPrompt.storageKey)).done,
      isTrue,
    );
    expect(launched, isEmpty);
  });

  testWidgets('arka plana dokunmak da durumu işaretler', (
    WidgetTester tester,
  ) async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final List<Uri> launched = <Uri>[];
    await pumpModal(tester, prefs: prefs, launched: launched);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(
      ReviewState.fromRaw(await prefs.read(ReviewPrompt.storageKey)).done,
      isTrue,
    );
    expect(launched, isEmpty);
  });
}
