import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/app_logger.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../data/datasources/preferences.dart';
import '../../../domain/repositories/security_repository.dart';
import 'lock_event.dart';
import 'lock_mode.dart';
import 'lock_state.dart';

class LockBloc extends Bloc<LockEvent, LockState> {
  LockBloc({
    required this.repository,
    required this.preferences,
    String language = 'tr',
  })  : _strings = AppStrings(language),
        super(const LockState(status: LockStatus.unknown)) {
    on<LockAppStarted>(_onStarted);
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
  final AppStrings _strings;

  Future<LockMode> _storedMode(bool hasPin) async {
    final String? raw = await preferences.read(AppConstants.prefLockMode);
    if (raw == null || raw.isEmpty) {
      // Eski kurulumlar için geriye uyumluluk: PIN varsa pin modu kabul edilir.
      return hasPin ? LockMode.pin : LockMode.off;
    }
    return LockMode.fromValue(raw);
  }

  LockStatus _initialStatus(LockMode mode, bool hasPin, bool available) =>
      switch (mode) {
        LockMode.off => LockStatus.unlocked,
        LockMode.pin => hasPin ? LockStatus.locked : LockStatus.unlocked,
        LockMode.device => available ? LockStatus.locked : LockStatus.unlocked,
      };

  Future<void> _onStarted(LockAppStarted event, Emitter<LockState> emit) async {
    try {
      await repository.initialize();
      final bool hasPin = await repository.hasPin();
      final bool available = await repository.isBiometricAvailable();
      final LockMode mode = await _storedMode(hasPin);
      emit(LockState(
        status: _initialStatus(mode, hasPin, available),
        mode: mode,
        biometricsAvailable: available,
        remainingLockout: await repository.remainingLockout(),
      ));
    } catch (error, stack) {
      // Fail closed: initialize hatası status'u unknown bırakırsa LockGate
      // çocuğu kilitsiz gösterir. Kilitli durum + görünür hata güvenlidir.
      AppLogger.warn('lock_init', error, stack);
      emit(LockState(
        status: LockStatus.locked,
        mode: state.mode,
        biometricsAvailable: state.biometricsAvailable,
        remainingLockout: await _safeRemainingLockout(),
        error: _strings.errorGeneric,
      ));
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
      LockPinCreated event, Emitter<LockState> emit) async {
    await repository.setPin(event.pin);
    emit(state.copyWith(
      status: LockStatus.unlocked,
      mode: state.mode == LockMode.off ? LockMode.pin : state.mode,
      clearError: true,
    ));
  }

  Future<void> _onPinCleared(
      LockPinCleared event, Emitter<LockState> emit) async {
    await repository.clearPin();
    emit(state.copyWith(
      status: LockStatus.unlocked,
      mode: state.mode == LockMode.pin ? LockMode.off : state.mode,
      clearError: true,
    ));
  }

  Future<void> _onPinSubmitted(
    LockPinSubmitted event,
    Emitter<LockState> emit,
  ) async {
    final bool ok = await repository.verifyPin(event.pin);
    if (ok) {
      emit(state.copyWith(status: LockStatus.unlocked, clearError: true));
      return;
    }
    emit(state.copyWith(
      clearError: true,
      error: _strings.wrongPin,
      remainingLockout: await repository.remainingLockout(),
    ));
  }

  Future<void> _onBiometric(
    LockBiometricRequested event,
    Emitter<LockState> emit,
  ) async {
    final bool ok = await repository.authenticateBiometric();
    if (ok) {
      emit(state.copyWith(status: LockStatus.unlocked, clearError: true));
    } else {
      emit(state.copyWith(error: _strings.biometricsUnavailable));
    }
  }

  void _onBackgrounded(LockAppBackgrounded event, Emitter<LockState> emit) =>
      repository.markBackgrounded();

  Future<void> _onResumed(LockAppResumed event, Emitter<LockState> emit) async {
    final bool lockEnabled = state.mode != LockMode.off;
    if (lockEnabled &&
        await repository.shouldLockOnResume(lockEnabled: lockEnabled)) {
      emit(state.copyWith(
        status: LockStatus.locked,
        clearError: true,
        remainingLockout: await repository.remainingLockout(),
      ));
    }
  }

  Future<void> _onModeSelected(
    LockModeSelected event,
    Emitter<LockState> emit,
  ) async {
    await preferences.write(AppConstants.prefLockMode, event.mode.value);
    final bool available = await repository.isBiometricAvailable();
    emit(state.copyWith(
      mode: event.mode,
      status: _initialStatus(event.mode, await repository.hasPin(), available),
      biometricsAvailable: available,
      clearError: true,
    ));
  }
}
