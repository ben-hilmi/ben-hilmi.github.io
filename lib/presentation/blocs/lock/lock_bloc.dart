import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/app_logger.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../data/datasources/preferences.dart';
import '../../../domain/repositories/security_repository.dart';
import 'lock_event.dart';
import 'lock_mode.dart';
import 'lock_state.dart';
import '../../../domain/services/journal_reminders.dart';

class LockBloc extends Bloc<LockEvent, LockState> {
  LockBloc({
    required this.repository,
    required this.preferences,
    String language = 'tr',
  }) : _strings = AppStrings(language),
       super(const LockState(status: LockStatus.unknown)) {
    on<LockAppStarted>(_onStarted);
    on<LockLanguageChanged>(_onLanguageChanged);
    on<LockPinSubmitted>(_onPinSubmitted);
    on<LockPinCreated>(_onPinCreated);
    on<LockPinCleared>(_onPinCleared);
    on<LockBiometricRequested>(_onBiometric);
    on<LockAppBackgrounded>(_onBackgrounded);
    on<LockAppResumed>(_onResumed);
    on<LockModeSelected>(_onModeSelected);
  }

  final SecurityRepository repository;
  final PreferencesStore preferences;
  AppStrings _strings;

  void _onLanguageChanged(LockLanguageChanged event, Emitter<LockState> emit) {
    _strings = AppStrings(event.language);
  }

  Future<LockMode> _storedMode(bool hasPin) async {
    final String? raw = await preferences.read(AppConstants.prefLockMode);
    final String? normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) {
      // Eski kurulumlar için geriye uyumluluk: PIN varsa pin modu kabul edilir.
      return hasPin ? LockMode.pin : LockMode.off;
    }
    if (!<String>{'off', 'device', 'pin'}.contains(normalized)) {
      AppLogger.warn('lock_mode', FormatException('Invalid lock mode: $raw'));
      final LockMode fallback = hasPin ? LockMode.pin : LockMode.off;
      await preferences.write(AppConstants.prefLockMode, fallback.value);
      return fallback;
    }
    return LockMode.fromValue(normalized);
  }

  LockStatus _initialStatus(LockMode mode) => switch (mode) {
    LockMode.off => LockStatus.unlocked,
    LockMode.pin || LockMode.device => LockStatus.locked,
  };

  Future<void> _onStarted(LockAppStarted event, Emitter<LockState> emit) async {
    try {
      await repository.initialize();
      final bool hasPin = await repository.hasPin();
      final bool available = await repository.isBiometricAvailable();
      final LockMode mode = await _storedMode(hasPin);
      final Duration? remainingLockout = await repository.remainingLockout();
      if (!isClosed) {
        emit(
          LockState(
            status: _initialStatus(mode),
            mode: mode,
            biometricsAvailable: available,
            remainingLockout: remainingLockout,
          ),
        );
      }
    } catch (error, stack) {
      // Fail closed: içerik gizli kalır, ancak kesinleşmemiş kilit modu için
      // PIN istenmez. LockGate initFailed durumunda retry ekranı çizer.
      AppLogger.warn('lock_init', error, stack);
      final Duration? remainingLockout = await _safeRemainingLockout();
      if (!isClosed) {
        emit(
          LockState(
            status: LockStatus.initFailed,
            mode: state.mode,
            biometricsAvailable: state.biometricsAvailable,
            remainingLockout: remainingLockout,
            error: _strings.errorGeneric,
          ),
        );
      }
    }
  }

  Future<Duration?> _safeRemainingLockout() async {
    try {
      return await repository.remainingLockout();
    } on Object {
      return null;
    }
  }

  Future<void> _onPinCreated(
    LockPinCreated event,
    Emitter<LockState> emit,
  ) async {
    bool saved = false;
    try {
      await repository.setPin(event.pin);
      final LockMode mode = state.mode == LockMode.off
          ? LockMode.pin
          : state.mode;
      await preferences.write(AppConstants.prefLockMode, mode.value);
      await JournalReminders.instance.setPrivacy(mode != LockMode.off);
      if (!isClosed) {
        emit(
          state.copyWith(
            status: LockStatus.unlocked,
            mode: mode,
            clearError: true,
          ),
        );
      }
      saved = true;
    } on Object {
      if (!isClosed) {
        emit(state.copyWith(error: _strings.errorGeneric));
      }
    } finally {
      if (event.completion != null && !event.completion!.isCompleted) {
        event.completion!.complete(saved);
      }
    }
  }

  Future<void> _onPinCleared(
    LockPinCleared event,
    Emitter<LockState> emit,
  ) async {
    bool saved = false;
    try {
      final LockMode mode = state.mode == LockMode.pin
          ? LockMode.off
          : state.mode;
      await preferences.write(AppConstants.prefLockMode, mode.value);
      await repository.clearPin();
      await JournalReminders.instance.setPrivacy(mode != LockMode.off);
      if (!isClosed) {
        emit(
          state.copyWith(
            status: LockStatus.unlocked,
            mode: mode,
            clearError: true,
          ),
        );
      }
      saved = true;
    } on Object {
      if (!isClosed) {
        emit(state.copyWith(error: _strings.errorGeneric));
      }
    } finally {
      if (event.completion != null && !event.completion!.isCompleted) {
        event.completion!.complete(saved);
      }
    }
  }

  Future<void> _onPinSubmitted(
    LockPinSubmitted event,
    Emitter<LockState> emit,
  ) async {
    try {
      final bool ok = await repository.verifyPin(event.pin);
      if (isClosed) return;
      if (ok) {
        emit(state.copyWith(status: LockStatus.unlocked, clearError: true));
        return;
      }
      final Duration? remainingLockout = await repository.remainingLockout();
      if (!isClosed) {
        emit(
          state.copyWith(
            clearError: true,
            error: _strings.wrongPin,
            remainingLockout: remainingLockout,
          ),
        );
      }
    } on Object catch (error, stack) {
      AppLogger.warn('lock_pin_verify', error, stack);
      if (!isClosed) {
        emit(state.copyWith(error: _strings.errorGeneric));
      }
    }
  }

  Future<void> _onBiometric(
    LockBiometricRequested event,
    Emitter<LockState> emit,
  ) async {
    // PIN modunda cihaz PIN/desen yoluyla atlatma olmasın: yalnızca gerçek
    // biyometri kabul edilir (biometricOnly: true). Device modunda platformun
    // varsayılan politikası (biyometri + cihaz kilidi) korunur.
    final bool pinMode = state.mode == LockMode.pin;
    try {
      final bool ok = await repository.authenticateBiometric(
        biometricOnly: pinMode,
        localizedReason: _strings.biometricReason,
      );
      if (isClosed) return;
      if (ok) {
        emit(state.copyWith(status: LockStatus.unlocked, clearError: true));
      } else {
        emit(state.copyWith(error: _strings.biometricsUnavailable));
      }
    } on Object catch (error, stack) {
      AppLogger.warn('lock_biometric', error, stack);
      if (!isClosed) {
        emit(state.copyWith(error: _strings.biometricsUnavailable));
      }
    }
  }

  void _onBackgrounded(LockAppBackgrounded event, Emitter<LockState> emit) =>
      repository.markBackgrounded();

  Future<void> _onResumed(LockAppResumed event, Emitter<LockState> emit) async {
    try {
      final bool lockEnabled = state.mode != LockMode.off;
      if (lockEnabled &&
          await repository.shouldLockOnResume(lockEnabled: lockEnabled)) {
        final Duration? remainingLockout = await repository.remainingLockout();
        if (!isClosed) {
          emit(
            state.copyWith(
              status: LockStatus.locked,
              clearError: true,
              remainingLockout: remainingLockout,
            ),
          );
        }
      }
    } on Object {
      // Okuma hatası kilit modunu doğrulamaz; PIN yerine retry kapısı güvenli.
      if (!isClosed) {
        emit(
          state.copyWith(
            status: LockStatus.initFailed,
            error: _strings.errorGeneric,
          ),
        );
      }
    } finally {
      if (event.completion != null && !event.completion!.isCompleted) {
        event.completion!.complete();
      }
    }
  }

  Future<void> _onModeSelected(
    LockModeSelected event,
    Emitter<LockState> emit,
  ) async {
    bool saved = false;
    try {
      final bool available = await repository.isBiometricAvailable();
      if (event.mode == LockMode.pin && !await repository.hasPin()) {
        throw StateError('PIN_REQUIRED');
      }
      if (event.mode == LockMode.device && !available) {
        throw StateError('DEVICE_LOCK_REQUIRED');
      }
      await JournalReminders.instance.setPrivacy(event.mode != LockMode.off);
      await preferences.write(AppConstants.prefLockMode, event.mode.value);
      if (!isClosed) {
        emit(
          state.copyWith(
            mode: event.mode,
            status: _initialStatus(event.mode),
            biometricsAvailable: available,
            clearError: true,
          ),
        );
      }
      saved = true;
    } on Object {
      if (!isClosed) {
        emit(state.copyWith(error: _strings.errorGeneric));
      }
    } finally {
      if (event.completion != null && !event.completion!.isCompleted) {
        event.completion!.complete(saved);
      }
    }
  }
}
