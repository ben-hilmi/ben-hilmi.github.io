import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/crypto_constants.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/crypto/pbkdf2.dart';
import 'package:memoria_flutter/core/error/safe_mode.dart';
import 'package:memoria_flutter/core/utils/memoria_feedback.dart';
import 'package:memoria_flutter/core/utils/presentation_preferences.dart';
import 'package:memoria_flutter/data/datasources/biometric.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';

import '../helpers/in_memory_day_store.dart';

PinHasher _fastHasher() => PinHasher(
  algorithm: Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 1, bits: 256),
);

void main() {
  test('yalnızca görsel tercih anahtarları silinir', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    for (final String key in AppConstants.safeModeKeys) {
      await prefs.write(key, 'value-$key');
    }
    for (final String key in SafeModeService.protectedKeys) {
      await prefs.write(key, 'protected-$key');
    }

    await SafeModeService(prefs).reset();

    for (final String key in AppConstants.safeModeKeys) {
      expect(await prefs.read(key), isNull, reason: '$key silinmeli');
    }
    for (final String key in SafeModeService.protectedKeys) {
      expect(await prefs.read(key), 'protected-$key', reason: '$key korunmalı');
    }
  });

  test(
    'reset bellek-içi görsel ve geri bildirim durumlarını da sıfırlar',
    () async {
      final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
      final bool originalEnabled = MemoriaFeedback.enabled;
      final bool originalSound = MemoriaFeedback.soundEnabled;
      final bool originalNative = MemoriaFeedback.nativeEnabled;
      final String originalAppearance =
          PresentationPreferences.noteAppearance.value;
      final ThemeTokens? originalPreview =
          PresentationPreferences.themePreview.value;
      addTearDown(() {
        MemoriaFeedback.enabled = originalEnabled;
        MemoriaFeedback.soundEnabled = originalSound;
        MemoriaFeedback.nativeEnabled = originalNative;
        PresentationPreferences.noteAppearance.value = originalAppearance;
        PresentationPreferences.themePreview.value = originalPreview;
      });

      MemoriaFeedback.enabled = false;
      MemoriaFeedback.soundEnabled = false;
      MemoriaFeedback.nativeEnabled = true;
      await PresentationPreferences.setNoteAppearance(prefs, 'plain');
      PresentationPreferences.themePreview.value = AppThemes.midnight;

      await SafeModeService(prefs).reset();

      expect(MemoriaFeedback.enabled, isTrue);
      expect(MemoriaFeedback.soundEnabled, isTrue);
      // Cihaz yeteneği bayrağı kullanıcı tercihi değildir; dokunulmaz.
      expect(MemoriaFeedback.nativeEnabled, isTrue);
      expect(PresentationPreferences.noteAppearance.value, 'framed');
      expect(PresentationPreferences.themePreview.value, isNull);
    },
  );

  test('afterReset çağrılır ve tema güvenli varsayılana döner', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    await prefs.write(AppConstants.prefTheme, 'blossom');
    bool called = false;

    await SafeModeService(prefs).reset(
      afterReset: () async {
        called = true;
        await prefs.write(AppConstants.prefTheme, 'midnight');
      },
    );

    expect(called, isTrue);
    expect(await prefs.read(AppConstants.prefTheme), 'midnight');
  });

  test('güvenli mod günlük verisi, PIN, satın alma ve ödülü korur', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final InMemorySecureKeyValueStore rewards = InMemorySecureKeyValueStore();
    final JournalRepositoryImpl journal = JournalRepositoryImpl(
      dayStore: InMemoryDayStore(),
      keyManager: KeyManager(InMemoryKeyStore()),
    );
    const String dateKey = '2026-11-19';
    await journal.upsertDay(dateKey, const <JournalEntry>[
      JournalEntry(id: 'a', time: '09:00', text: 'Korunacak not'),
    ]);

    final ThemeRepositoryImpl theme = ThemeRepositoryImpl(
      preferences: prefs,
      rewards: rewards,
      purchasedThemeIds: <String>{'blossom'},
    );
    await theme.initialize();
    await theme.select('blossom');
    await theme.grantRewardedAccess('sage');

    final SecurityRepositoryImpl security = SecurityRepositoryImpl(
      preferences: prefs,
      secure: InMemorySecureKeyValueStore(),
      biometrics: FakeBiometricAuthenticator(),
      hasher: _fastHasher(),
    );
    await security.setPin('1234');
    await prefs.write(AppConstants.prefMigratedV3, 'true');
    await prefs.write(AppConstants.prefTheme, 'blossom');
    await prefs.write(CryptoConstants.legacyLocalEntriesKey, 'eski-veri');

    await SafeModeService(prefs)
        .reset(afterReset: () => theme.select(AppConstants.defaultThemeId));

    // Görsel tercihler sıfırlandı.
    expect(theme.current.id, AppConstants.defaultThemeId);
    // Veri ve yetkiler birebir korundu.
    expect((await journal.snapshot())[dateKey]!.single.text, 'Korunacak not');
    expect(await security.hasPin(), isTrue);
    expect(await security.verifyPin('1234'), isTrue);
    expect(theme.purchasedThemeIds, contains('blossom'));
    expect(theme.rewardUntil, isNotNull);
    expect(await rewards.read(AppConstants.prefSageRewardUntil), isNotNull);
    expect(await prefs.read(AppConstants.prefMigratedV3), 'true');
    expect(
      await prefs.read(CryptoConstants.legacyLocalEntriesKey),
      'eski-veri',
    );
  });
}
