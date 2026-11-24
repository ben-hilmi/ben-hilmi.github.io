import 'dart:async';

/// Rewarded callback sırasından bağımsız olarak ödülü korur.
///
/// Bazı platformlarda `onUserEarnedReward`, `onAdDismissedFullScreenContent`
/// sonrası teslim edilir. Dismissal kısa bir tolerans penceresiyle ertelenir;
/// bu süre içinde ödül gelirse `true`, gelmezse `false` tamamlanır. Ödül
/// callback'i zaten sonuçlandıysa ikinci callback sonucu değiştirmez.
class RewardedAdCompletion {
  RewardedAdCompletion({this.grace = const Duration(milliseconds: 300)});

  final Duration grace;
  final Completer<bool> _completer = Completer<bool>();
  Timer? _dismissTimer;

  Future<bool> get future => _completer.future;

  void earned() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    if (!_completer.isCompleted) _completer.complete(true);
  }

  void dismissed() {
    if (_completer.isCompleted) return;
    _dismissTimer?.cancel();
    _dismissTimer = Timer(grace, () {
      _dismissTimer = null;
      if (!_completer.isCompleted) _completer.complete(false);
    });
  }

  void failed() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    if (!_completer.isCompleted) _completer.complete(false);
  }

  void dispose() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    if (!_completer.isCompleted) _completer.complete(false);
  }
}
