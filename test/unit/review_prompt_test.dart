import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/domain/services/review_prompt.dart';

/// Vite `utils/reviewPrompt.js` birebir davranış testleri.
void main() {
  group('ReviewState', () {
    test('varsayılan durum boş sayaç ve done=false', () {
      expect(
        ReviewState.fromRaw(null),
        const ReviewState(count: 0, done: false),
      );
      expect(
        ReviewState.fromRaw('bozuk json'),
        const ReviewState(count: 0, done: false),
      );
    });

    test('şema count/done alanlarından oluşur', () {
      const ReviewState state = ReviewState(count: 4, done: false);
      expect(state.raw, '{"count":4,"done":false}');
      expect(ReviewState.fromRaw(state.raw), state);
    });

    test('5. yeni notta prompt tetiklenir', () {
      ReviewState state = ReviewState.empty;
      for (int i = 0; i < 4; i++) {
        state = state.recordNote();
        expect(ReviewPrompt.shouldPrompt(state), isFalse);
      }
      state = state.recordNote();
      expect(state.count, 5);
      expect(ReviewPrompt.shouldPrompt(state), isTrue);
    });

    test('done=true ise sayaç ilerlemez ve tekrar sorulmaz', () {
      ReviewState state = ReviewState.empty.markDone();
      for (int i = 0; i < 20; i++) {
        state = state.recordNote();
      }
      expect(state.count, 0);
      expect(ReviewPrompt.shouldPrompt(state), isFalse);
      expect(state.done, isTrue);
    });

    test('markDone yalnızca done alanını değiştirir', () {
      const ReviewState state = ReviewState(count: 7, done: false);
      final ReviewState done = state.markDone();
      expect(done.count, 7);
      expect(done.done, isTrue);
      expect(done.markDone(), done);
    });

    test('sayısal count string ise 0 kabul edilir', () {
      final ReviewState state = ReviewState.fromRaw(
        '{"count":"7","done":"true"}',
      );
      expect(state.count, 0);
      expect(state.done, isFalse);
    });
  });

  test('Play Store adresi gerçek paket adını kullanır', () {
    expect(ReviewPrompt.playStorePackage, 'com.memoriacards.app');
    expect(
      ReviewPrompt.playStoreUrl,
      'https://play.google.com/store/apps/details?id=com.memoriacards.app',
    );
    expect(ReviewPrompt.storageKey, 'memoria_review_prompt_state');
    expect(ReviewPrompt.targetNoteCount, 5);
  });
}
