import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/i18n/lock_strings.dart';
import 'package:memoria_flutter/data/datasources/biometric.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_bloc.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_event.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_mode.dart';
import 'package:memoria_flutter/presentation/blocs/lock/lock_state.dart';

void main() {
  const languages = <String>['tr', 'en', 'de', 'ja', 'ko', 'zh', 'pt'];
  late InMemoryPreferencesStore prefs;
  late FakeBiometricAuthenticator biometrics;
  late SecurityRepositoryImpl repository;
  late LockBloc bloc;

  setUp(() {
    prefs = InMemoryPreferencesStore();
    biometrics = FakeBiometricAuthenticator(available: true);
    repository = SecurityRepositoryImpl(
      preferences: prefs,
      secure: InMemorySecureKeyValueStore(),
      biometrics: biometrics,
    );
    bloc = LockBloc(repository: repository, preferences: prefs);
  });

  tearDown(() => bloc.close());

  Future<LockState> start() async {
    final Future<LockState> settled = bloc.stream.firstWhere(
      (LockState state) => state.status != LockStatus.unknown,
    );
    bloc.add(const LockAppStarted());
    return settled;
  }

  test('kayıtlı mod yoksa PIN olmadan kapalı başlar', () async {
    final LockState state = await start();
    expect(state.mode, LockMode.off);
    expect(state.status, LockStatus.unlocked);
  });

  test('eski kurulumda PIN varsa pin modu devralınır', () async {
    await repository.setPin('1234');
    final LockState state = await start();
    expect(state.mode, LockMode.pin);
    expect(state.status, LockStatus.locked);
  });

  test('cihaz modu biyometri varsa kilitli başlar', () async {
    await prefs.write(AppConstants.prefLockMode, 'device');
    final LockState state = await start();
    expect(state.mode, LockMode.device);
    expect(state.status, LockStatus.locked);
    expect(state.biometricsAvailable, isTrue);
  });

  test(
    'cihaz kimlik doğrulaması kullanılamıyorsa içerik kilitli kalır',
    () async {
      await prefs.write(AppConstants.prefLockMode, 'device');
      biometrics.available = false;
      final LockState state = await start();
      expect(state.mode, LockMode.device);
      expect(state.status, LockStatus.locked);
      expect(state.biometricsAvailable, isFalse);
    },
  );

  test('mod seçimi kalıcıya yazılır ve kilidi hemen uygular', () async {
    await start();
    final Future<LockState> selected = bloc.stream.firstWhere(
      (LockState s) => s.mode == LockMode.device,
    );
    bloc.add(const LockModeSelected(LockMode.device));
    final LockState state = await selected;

    expect(await prefs.read(AppConstants.prefLockMode), 'device');
    expect(state.status, LockStatus.locked);
  });

  test('kapalı modda arka plandan dönüş kilit açmaz', () async {
    await repository.setPin('1234');
    await prefs.write(AppConstants.prefLockMode, 'off');
    await start();

    repository.markBackgrounded();
    bloc.add(const LockAppResumed());
    await Future<void>.delayed(Duration.zero);

    expect(bloc.state.mode, LockMode.off);
    expect(bloc.state.status, LockStatus.unlocked);
  });

  test(
    'PIN modunda biyometri cihaz kilit alternatifi olarak kabul edilmez',
    () async {
      await repository.setPin('1234');
      await start();
      final Future<LockState> unlocked = bloc.stream.firstWhere(
        (LockState s) => s.status == LockStatus.unlocked,
      );
      bloc.add(const LockBiometricRequested());
      await unlocked;

      expect(biometrics.lastBiometricOnly, isTrue);
      expect(bloc.state.status, LockStatus.unlocked);
    },
  );

  test('LockStrings 7 dilde de Vite fallback ipuçlarını üretir', () {
    for (final String language in languages) {
      final LockStrings strings = LockStrings(language);
      expect(strings.pinDisabledHint, 'Ek gizlilik için PIN ekleyin');
      expect(strings.appLock, isNotEmpty);
      expect(strings.lockBrowser, isNotEmpty);
      expect(strings.lockChanged, isNotEmpty);
    }
  });
}
