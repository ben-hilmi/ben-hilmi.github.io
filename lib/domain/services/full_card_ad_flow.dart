import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../data/datasources/preferences.dart';
import '../../domain/entities/ad_native.dart';
import '../../domain/repositories/ad_repository.dart';
import 'ad_timing.dart';
import 'full_card_ad_cadence.dart';
import 'full_card_ad_diagnostics.dart';

/// Tam kart reklamın görünür hareket durumu.
class FullCardAdMotion {
  const FullCardAdMotion({
    required this.direction,
    required this.progress,
    required this.settling,
    required this.duration,
  });

  final String direction;
  final double progress;
  final bool settling;
  final int duration;

  FullCardAdMotion copyWith({
    String? direction,
    double? progress,
    bool? settling,
    int? duration,
  }) => FullCardAdMotion(
    direction: direction ?? this.direction,
    progress: progress ?? this.progress,
    settling: settling ?? this.settling,
    duration: duration ?? this.duration,
  );
}

/// Vite `useFullCardAdFlow` dönüş değerinin Dart karşılığı.
class FullCardAdFlowState {
  const FullCardAdFlowState({
    required this.slotId,
    required this.fromKey,
    required this.toKey,
    required this.direction,
    required this.active,
    this.motion,
  });

  final String slotId;
  final String fromKey;
  final String toKey;
  final String direction;
  final bool active;
  final FullCardAdMotion? motion;

  /// Reklamın altında görünen tarih (Vite `previewDate`).
  String get previewKey => motion == null ? fromKey : _motionExitKey();

  String _motionExitKey() {
    final String dir = motion!.direction;
    if (dir == 'up') return _addYears(fromKey, 1);
    if (dir == 'down') return _addYears(fromKey, -1);
    if (dir == 'forward' || dir == direction) return toKey;
    return fromKey;
  }

  FullCardAdFlowState copyWith({
    String? slotId,
    String? fromKey,
    String? toKey,
    String? direction,
    bool? active,
    FullCardAdMotion? motion,
    bool clearMotion = false,
  }) => FullCardAdFlowState(
    slotId: slotId ?? this.slotId,
    fromKey: fromKey ?? this.fromKey,
    toKey: toKey ?? this.toKey,
    direction: direction ?? this.direction,
    active: active ?? this.active,
    motion: clearMotion ? null : motion ?? this.motion,
  );
}

String _addYears(String key, int years) {
  final DateTime date = JournalDateUtils.parse(key);
  return JournalDateUtils.key(JournalDateUtils.addYears(date, years));
}

/// Vite `useHomeNativeAd` + `useFullCardAdFlow` birleşik Dart portu.
class FullCardAdFlow {
  FullCardAdFlow({
    required this.preferences,
    required this.ads,
    required this.diagnostics,
    required this.onCommit,
    bool? isAndroid,
    String Function()? localDay,
    DateTime Function()? now,
  }) : _isAndroid =
           isAndroid ?? defaultTargetPlatform == TargetPlatform.android,
       _localDay = localDay ?? JournalDateUtils.todayKey,
       _now = now ?? DateTime.now {
    _timing = AdTiming(preferences, now: _now);
    _nativeSub = ads.nativeEvents.listen(_onNativeEvent);
  }

  final PreferencesStore preferences;
  final AdRepository ads;
  final FullCardAdDiagnostics diagnostics;

  /// Tarih yalnızca reklam kapatıldığında buradan işlenir.
  final void Function(String nextDateKey, String axis) onCommit;

  final bool _isAndroid;
  final String Function() _localDay;
  final DateTime Function() _now;

  late final AdTiming _timing;
  late final StreamSubscription<AdNativeEvent> _nativeSub;
  bool _disposed = false;

  final ValueNotifier<FullCardAdFlowState?> state =
      ValueNotifier<FullCardAdFlowState?>(null);

  /// Kadans/önbellek değişimlerinde PageView kilidini yeniden değerlendirir.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  void _bump() {
    if (_disposed) return;
    revision.value++;
  }

  FullCardCadence? _cadence;
  AdNativeStyle? _style;
  String _slotId = const Uuid().v4();
  String _today = '';
  String _currentDateKey = '';
  bool _eligible = false;
  bool _blocked = false;
  bool _started = false;

  /// `beforeNavigate` senkron giriş kilidi: ilk `await`'tan önce kurulur;
  /// aynı karede gelen ikinci yatay gezinme olayı reklamı yeniden açamaz.
  bool _navigationPending = false;
  DateTime? _readyUntil;
  Timer? _warmupTimer;
  Timer? _retryTimer;
  Timer? _expiryTimer;
  final Set<String> _consumed = <String>{};
  final Map<String, FullCardCadence> _presentations =
      <String, FullCardCadence>{};

  bool get active => state.value?.active ?? false;
  bool get due => _cadence == null ? false : cadenceDue(_seededCadence());
  String get slotId => _slotId;

  /// PageView bu bayrak açıkken yatay gesture'ı almaz; uygulama kendi
  /// eşiğini aşınca reklamı açar (Vite `beforeNavigate`).
  bool get gateArmed =>
      _eligible &&
      !_blocked &&
      !active &&
      due &&
      !_consumed.contains(_slotId) &&
      ads.isNativeReady(AdNativePlacement.homeNative) &&
      (_readyUntil == null || _now().isBefore(_readyUntil!));

  Future<void> initialize({
    required String currentDateKey,
    required AdNativeStyle style,
  }) async {
    if (_disposed) return;
    _style = style;
    _currentDateKey = currentDateKey;
    _today = _localDay();
    await _timing.ensureInstallTimeRecorded(_now());
    try {
      final String? raw = await preferences.read(
        AppConstants.prefFullCardCadence,
      );
      _cadence = readCadence(raw, _today, _currentDateKey);
    } on Object {
      _cadence = readCadence(null, _today, _currentDateKey);
    }
    // UMP onayı repository içinde kontrol edilir; uygunluk yalnızca platform
    // ve kurulum nezaketi ile belirlenir (Vite `useHomeNativeAd.js:24`).
    _eligible = _isAndroid && !await _timing.isInstallGraceActive(_now());
    if (_disposed || !_eligible) return;
    _started = true;
    _warmupTimer?.cancel();
    _warmupTimer = Timer(
      AppConstants.nativeWarmup,
      () => unawaited(_prepare()),
    );
  }

  Future<void> setStyle(AdNativeStyle style) async {
    if (_disposed) return;
    _style = style;
    if (_started) await _prepare();
  }

  void setBlocked(bool blocked) {
    if (_disposed || _blocked == blocked) return;
    _blocked = blocked;
    _bump();
    if (blocked && active) close(direction: 'forward', commit: false);
  }

  void refreshDate(String currentDateKey) {
    if (_disposed) return;
    final String today = _localDay();
    if (_currentDateKey == currentDateKey && _today == today) return;
    _currentDateKey = currentDateKey;
    _today = today;
    _cadence = seedCadence(_seededCadence(), today, currentDateKey);
    _bump();
    unawaited(_saveCadence());
  }

  FullCardCadence _seededCadence() =>
      seedCadence(_cadence, _today, _currentDateKey);

  Future<void> _saveCadence() async {
    final FullCardCadence cadence = _seededCadence();
    _cadence = cadence;
    try {
      await preferences.write(
        AppConstants.prefFullCardCadence,
        _cadenceToStorageJson(cadence),
      );
    } on Object {
      // Reklam tercihi yazılamazsa günlük kullanımı etkilenmez.
    }
    _bump();
  }

  String _cadenceToStorageJson(FullCardCadence cadence) =>
      '{"version":${cadence.version},"day":"${cadence.day}",'
      '"visited":[${cadence.visited.map((String d) => '"$d"').join(',')}],'
      '"progress":${cadence.progress},"hasShown":${cadence.hasShown}}';

  Future<void> _prepare() async {
    if (_disposed || !_eligible || _style == null) return;
    if (ads.isNativeReady(AdNativePlacement.homeNative)) return;
    await ads.loadNative(
      placement: AdNativePlacement.homeNative,
      slotId: _slotId,
      style: _style!,
    );
  }

  void _onNativeEvent(AdNativeEvent event) {
    if (_disposed) return;
    if (event.placement != AdNativePlacement.homeNative) return;
    switch (event.status) {
      case AdNativeStatus.ready:
        if (event.gesture == AdNativeGesture.presented) {
          if (event.slotId == _slotId || _consumed.contains(event.slotId)) {
            unawaited(_onAdPresented(event.slotId ?? _slotId));
          }
          return;
        }
        _readyUntil = event.expiresAt;
        _bump();
        _expiryTimer?.cancel();
        final int remaining =
            _readyUntil?.difference(_now()).inMilliseconds ?? 0;
        if (remaining > 0) {
          _expiryTimer = Timer(Duration(milliseconds: remaining), () {
            _readyUntil = null;
            unawaited(_prepare());
          });
        }
        break;
      case AdNativeStatus.failed:
        _readyUntil = null;
        _bump();
        _scheduleRetry();
        break;
      case AdNativeStatus.suspended:
      case AdNativeStatus.idle:
      case AdNativeStatus.loading:
        break;
    }
  }

  void _scheduleRetry() {
    if (_retryTimer?.isActive ?? false) return;
    _retryTimer = Timer(const Duration(seconds: 60), () {
      _retryTimer = null;
      unawaited(_prepare());
    });
  }

  /// Vite `beforeNavigate`. `true` dönerse gezinme ertelenir ve reklam açılır.
  Future<bool> beforeNavigate({
    required String axis,
    required String direction,
    required String fromKey,
    required String toKey,
  }) async {
    if (_navigationPending) return false;
    _navigationPending = true;
    try {
      if (_disposed || _blocked) return false;
      final FullCardAdFlowState? open = state.value;
      if (open != null && open.active) {
        await close(direction: direction, commit: true);
        return true;
      }
      if (axis != 'horizontal' || !gateArmed) {
        if (axis == 'horizontal' && _eligible && due) {
          await diagnostics.record('deferred');
        }
        return false;
      }
      await diagnostics.record('opportunity');
      _consumed.add(_slotId);
      if (_consumed.length > AppConstants.nativeMaxTrackedIds) {
        _consumed.remove(_consumed.first);
      }
      _presentations[_slotId] = FullCardCadence.fresh(_today, _currentDateKey);
      if (_presentations.length > AppConstants.nativeMaxTrackedIds) {
        _presentations.remove(_presentations.keys.first);
      }
      state.value = FullCardAdFlowState(
        slotId: _slotId,
        fromKey: fromKey,
        toKey: toKey,
        direction: direction,
        active: true,
      );
      _bump();
      await diagnostics.record(
        'requested',
        details: <String, Object?>{'slotId': _slotId, 'direction': direction},
      );
      return true;
    } finally {
      _navigationPending = false;
    }
  }

  void onGesture({
    required String id,
    required String action,
    String? direction,
    double progress = 0,
    bool finish = false,
    int duration = 0,
    bool settled = false,
  }) {
    if (_disposed) return;
    if (action == 'presented') {
      if (_consumed.contains(id)) unawaited(_onAdPresented(id));
      return;
    }
    final FullCardAdFlowState? flow = state.value;
    if (flow == null || !flow.active || flow.slotId != id) return;
    if (action == 'dismiss') {
      unawaited(
        close(
          direction: direction ?? 'forward',
          commit: true,
          settled: settled,
        ),
      );
      return;
    }
    if (action != 'start' && action != 'move' && action != 'settle') return;
    if (direction != 'left' &&
        direction != 'right' &&
        direction != 'up' &&
        direction != 'down') {
      return;
    }
    final String dir = direction ?? 'left';
    final double clamped = progress < 0
        ? 0
        : progress > 1
        ? 1
        : progress;
    final int clampedDuration = duration < 0
        ? 0
        : duration > 400
        ? 400
        : duration;
    final FullCardAdMotion motion = action == 'start'
        ? FullCardAdMotion(
            direction: dir,
            progress: 0,
            settling: false,
            duration: 0,
          )
        : action == 'settle'
        ? FullCardAdMotion(
            direction: dir,
            progress: finish ? 1 : 0,
            settling: true,
            duration: clampedDuration,
          )
        : (flow.motion ??
                  FullCardAdMotion(
                    direction: dir,
                    progress: 0,
                    settling: false,
                    duration: 0,
                  ))
              .copyWith(
                direction: dir,
                progress: clamped,
                settling: false,
                duration: 0,
              );
    state.value = flow.copyWith(motion: motion);
  }

  Future<void> _onAdPresented(String id) async {
    if (_disposed) return;
    final FullCardCadence? sinceOpen = _presentations.remove(id);
    if (sinceOpen == null) return;
    await diagnostics.record('presented');
    // Daha yeni bir sunum, onaylanmamış eski denemelerin yerini alır.
    _presentations.clear();
    _cadence = recordCadencePresentation(
      _seededCadence(),
      day: _today,
      anchor: _currentDateKey,
      sinceOpen: sinceOpen,
    );
    await _saveCadence();
    _rotateSlot();
  }

  void _rotateSlot() {
    _slotId = const Uuid().v4();
    _consumed.removeWhere((String id) => !_presentations.containsKey(id));
  }

  Future<void> close({
    required String direction,
    required bool commit,
    bool settled = false,
  }) async {
    if (_disposed) return;
    final FullCardAdFlowState? flow = state.value;
    if (flow == null || !flow.active) return;
    final String nextKey = _exitKey(flow, direction);
    final bool canCommit =
        commit && !_blocked && _currentDateKey == flow.fromKey;
    state.value = flow.copyWith(active: false);
    ads.releaseNativeView(AdNativePlacement.homeNative, flow.slotId);
    if (canCommit) {
      final String axis = direction == 'up' || direction == 'down'
          ? 'vertical'
          : 'horizontal';
      onCommit(nextKey, axis);
      unawaited(
        _onDayVisited(fromKey: flow.fromKey, toKey: nextKey, axis: axis),
      );
    }
    await diagnostics.record(
      'closed',
      details: <String, Object?>{
        'committed': canCommit,
        'settled': settled,
        'direction': direction,
      },
    );
    state.value = null;
    _bump();
    _rotateSlot();
    _expiryTimer?.cancel();
    _readyUntil = null;
    unawaited(_prepare());
  }

  String _exitKey(FullCardAdFlowState flow, String direction) {
    if (direction == 'up') return _addYears(flow.fromKey, 1);
    if (direction == 'down') return _addYears(flow.fromKey, -1);
    if (direction == 'forward' || direction == flow.direction) {
      return flow.toKey;
    }
    return flow.fromKey;
  }

  Future<void> _onDayVisited({
    required String fromKey,
    required String toKey,
    required String axis,
  }) async {
    _cadence = visitDay(
      _seededCadence(),
      day: _today,
      from: fromKey,
      to: toKey,
      axis: axis,
    );
    for (final MapEntry<String, FullCardCadence> entry
        in _presentations.entries) {
      if (entry.value.day == _today) {
        _presentations[entry.key] = visitDay(
          entry.value,
          day: _today,
          from: fromKey,
          to: toKey,
          axis: axis,
        );
      }
    }
    await _saveCadence();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _warmupTimer?.cancel();
    _retryTimer?.cancel();
    _expiryTimer?.cancel();
    _nativeSub.cancel();
    state.dispose();
    revision.dispose();
  }
}
