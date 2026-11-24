import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_event.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_mode.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_state.dart';

class _ResumeSpySecurityRepository extends NoOpSecurityRepository {
  bool? lastLockEnabled;

  @override
  Future<bool> shouldLockOnResume({required bool lockEnabled}) async {
    lastLockEnabled = lockEnabled;
    return true;
  }
}

class _PinSpySecurityRepository extends NoOpSecurityRepository {
  @override
  Future<bool> hasPin() async => true;
}

class _FailingSecurityRepository extends NoOpSecurityRepository {
  @override
  Future<void> initialize() async => throw StateError('platform failure');
}

void main() {
  late InMemoryPreferencesStore prefs;
  late LockBloc bloc;

  setUp(() => prefs = InMemoryPreferencesStore());
  tearDown(() => bloc.close());

  Future<LockState> start(LockBloc target) async {
    final Future<LockState> settled = target.stream.firstWhere(
      (LockState state) => state.status != LockStatus.unknown,
    );
    target.add(const LockAppStarted());
    return settled;
  }

  test('cihaz modunda PIN olmasa bile lockEnabled true ile sorulur', () async {
    final _ResumeSpySecurityRepository repository =
        _ResumeSpySecurityRepository();
    await prefs.write(AppConstants.prefLockMode, LockMode.device.value);
    bloc = LockBloc(repository: repository, preferences: prefs);
    await start(bloc);

    bloc.add(const LockAppResumed());
    await Future<void>.delayed(Duration.zero);

    expect(repository.lastLockEnabled, isTrue);
    expect(bloc.state.status, LockStatus.locked);
  });

  test('kapalı modda shouldLockOnResume çağrılmaz', () async {
    final _ResumeSpySecurityRepository repository =
        _ResumeSpySecurityRepository();
    await prefs.write(AppConstants.prefLockMode, LockMode.off.value);
    bloc = LockBloc(repository: repository, preferences: prefs);
    await start(bloc);

    bloc.add(const LockAppResumed());
    await Future<void>.delayed(Duration.zero);

    expect(repository.lastLockEnabled, isNull);
    expect(bloc.state.status, LockStatus.unlocked);
  });

  test('başlatma hatası kilitli ve açıklamalı durum üretir', () async {
    bloc = LockBloc(
      repository: _FailingSecurityRepository(),
      preferences: prefs,
    );

    final LockState state = await start(bloc);

    expect(state.status, LockStatus.locked);
    expect(state.error, isNotNull);
  });

  test(
    'bozuk prefLockMode + PIN yok -> kilitsiz açılır ve normalize edilir',
    () async {
      await prefs.write(AppConstants.prefLockMode, 'bozuk');
      bloc = LockBloc(
        repository: _ResumeSpySecurityRepository(),
        preferences: prefs,
      );

      final LockState state = await start(bloc);

      expect(state.status, LockStatus.unlocked);
      expect(state.mode, LockMode.off);
      expect(await prefs.read(AppConstants.prefLockMode), LockMode.off.value);
    },
  );

  test('bozuk prefLockMode + PIN var -> pin moduna normalize edilir', () async {
    await prefs.write(AppConstants.prefLockMode, 'bozuk');
    bloc = LockBloc(
      repository: _PinSpySecurityRepository(),
      preferences: prefs,
    );

    final LockState state = await start(bloc);

    expect(state.status, LockStatus.locked);
    expect(state.mode, LockMode.pin);
    expect(await prefs.read(AppConstants.prefLockMode), LockMode.pin.value);
  });
}
