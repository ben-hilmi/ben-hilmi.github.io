import 'dart:convert';

/// Vite `utils/reviewPrompt.js` birebir Dart portu.
///
/// Saf Dart olduğu için doğrudan unit test edilir; kalıcılık tercih deposunda
/// (`memoria_review_prompt_state`) tutulur, okuma/yazma çağıran taraftadır.
abstract final class ReviewPrompt {
  static const String storageKey = 'memoria_review_prompt_state';
  static const int targetNoteCount = 5;
  static const String playStorePackage = 'com.memoriacards.app';
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=$playStorePackage';

  /// 5. yeni not kaydından sonra istenir (`recordNoteAndCheckShouldPrompt`).
  static bool shouldPrompt(ReviewState state) =>
      !state.done && state.count >= targetNoteCount;
}

/// Vite `getReviewState()` çıktısı: `{"count":n,"done":bool}`.
class ReviewState {
  const ReviewState({required this.count, required this.done});

  static const ReviewState empty = ReviewState(count: 0, done: false);

  final int count;
  final bool done;

  @override
  bool operator ==(Object other) =>
      other is ReviewState && other.count == count && other.done == done;

  @override
  int get hashCode => Object.hash(count, done);

  ReviewState copyWith({int? count, bool? done}) => ReviewState(
        count: count ?? this.count,
        done: done ?? this.done,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'count': count,
        'done': done,
      };

  String get raw => jsonEncode(toJson());

  /// Bozuk/erişilemez bir değer varsayılan duruma düşer (Vite `catch` dalı).
  static ReviewState fromRaw(String? raw) {
    if (raw == null || raw.isEmpty) return ReviewState.empty;
    try {
      final Object? value = jsonDecode(raw);
      if (value is! Map) return ReviewState.empty;
      final Object? count = value['count'];
      final Object? done = value['done'];
      return ReviewState(
        count: count is int ? count : (count is num ? count.toInt() : 0),
        done: done is bool ? done : false,
      );
    } catch (_) {
      return ReviewState.empty;
    }
  }

  /// Vite `recordNoteAndCheckShouldPrompt()` — yeni (düzenleme olmayan) not
  /// kayıtlarını sayar. `done` true ise sayaç ilerlemez ve hiçbir zaman yeniden
  /// sorulmaz.
  ReviewState recordNote() {
    if (done) return this;
    return copyWith(count: count + 1);
  }

  /// Vite `markReviewDismissedOrDone()` — kabul, ret, arka plan ve Escape.
  ReviewState markDone() => copyWith(done: true);
}
