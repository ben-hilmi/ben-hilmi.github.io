import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';

void main() {
  test(
    'satın alma hakları sonradan gelince saklı premium seçim geri gelir',
    () async {
      final ThemeRepositoryImpl repository = ThemeRepositoryImpl(
        preferences: InMemoryPreferencesStore(<String, String>{
          AppConstants.prefTheme: 'blossom',
        }),
        rewards: InMemorySecureKeyValueStore(),
      );
      await repository.initialize();
      expect(repository.current.id, 'midnight');
      await repository.setPurchasedThemeIds(<String>{'blossom'});
      expect(repository.current.id, 'blossom');
      await repository.close();
    },
  );

  test(
    'geç gelen satın alma olayı kullanıcının yeni tema seçimini ezmez',
    () async {
      final ThemeRepositoryImpl repository = ThemeRepositoryImpl(
        preferences: InMemoryPreferencesStore(<String, String>{
          AppConstants.prefTheme: 'blossom',
        }),
        rewards: InMemorySecureKeyValueStore(),
      );
      await repository.initialize();
      await repository.select('light');
      await repository.setPurchasedThemeIds(<String>{'blossom'});
      expect(repository.current.id, 'light');
      await repository.close();
    },
  );
  final DateTime base = DateTime(2026, 11, 18, 12);

  ThemeRepositoryImpl build({
    required PreferencesStore preferences,
    required SecureKeyValueStore rewards,
    DateTime Function()? now,
    Set<String> purchased = const <String>{},
  }) {
    return ThemeRepositoryImpl(
      preferences: preferences,
      rewards: rewards,
      now: now,
      purchasedThemeIds: purchased,
    );
  }

  test('varsayılan tema midnight', () async {
    final ThemeRepositoryImpl repository = build(
      preferences: InMemoryPreferencesStore(),
      rewards: InMemorySecureKeyValueStore(),
      now: () => base,
    );
    await repository.initialize();
    expect(repository.current.id, 'midnight');
    await repository.close();
  });

  test('ücretsiz tema seçimi kalıcı', () async {
    final PreferencesStore preferences = InMemoryPreferencesStore();
    final ThemeRepositoryImpl repository = build(
      preferences: preferences,
      rewards: InMemorySecureKeyValueStore(),
      now: () => base,
    );
    await repository.select('glass');
    expect(repository.current.id, 'glass');

    final ThemeRepositoryImpl reopened = build(
      preferences: preferences,
      rewards: InMemorySecureKeyValueStore(),
      now: () => base,
    );
    await reopened.initialize();
    expect(reopened.current.id, 'glass');
    await repository.close();
    await reopened.close();
  });

  test('premium tema kilitliyse seçilemez', () async {
    final ThemeRepositoryImpl repository = build(
      preferences: InMemoryPreferencesStore(),
      rewards: InMemorySecureKeyValueStore(),
      now: () => base,
    );
    expect(repository.isUnlocked('blossom'), isFalse);
    expect(() => repository.select('blossom'), throwsA(isA<StateError>()));
    expect(repository.current.id, 'midnight');
    await repository.close();
  });

  test('rewarded ödül 7 gün erişim verir', () async {
    final PreferencesStore preferences = InMemoryPreferencesStore();
    final SecureKeyValueStore rewards = InMemorySecureKeyValueStore();
    final ThemeRepositoryImpl repository = build(
      preferences: preferences,
      rewards: rewards,
      now: () => base,
    );
    await repository.grantRewardedAccess('sage');
    expect(repository.isUnlocked('sage'), isTrue);

    final ThemeRepositoryImpl reopened = build(
      preferences: preferences,
      rewards: rewards,
      now: () => base.add(AppConstants.rewardedThemeDuration),
    );
    await reopened.initialize();
    expect(reopened.isUnlocked('sage'), isFalse);
    expect(reopened.current.id, 'midnight');
    await repository.close();
    await reopened.close();
  });

  test('ödül süreleri AAB gibi tema başına tutulur', () async {
    final SecureKeyValueStore rewards = InMemorySecureKeyValueStore();
    final ThemeRepositoryImpl repository = build(
      preferences: InMemoryPreferencesStore(),
      rewards: rewards,
      now: () => base,
    );
    await repository.grantRewardedAccess('sage');
    expect(repository.isUnlocked('sage'), isTrue);
    expect(repository.isUnlocked('blossom'), isFalse);
    expect(await rewards.read(AppConstants.prefSageRewardUntil), isNotNull);
    expect(await rewards.read(AppConstants.prefBlossomRewardUntil), isNull);

    await repository.grantRewardedAccess('blossom');
    expect(repository.isUnlocked('blossom'), isTrue);
    expect(
      repository.rewardUntilFor('sage'),
      base.add(AppConstants.rewardedThemeDuration),
    );
    await repository.close();
  });

  test('satın alınan tema süresiz açılır', () async {
    final ThemeRepositoryImpl repository = build(
      preferences: InMemoryPreferencesStore(),
      rewards: InMemorySecureKeyValueStore(),
      now: () => base.add(const Duration(days: 400)),
      purchased: <String>{'blossom'},
    );
    await repository.select('blossom');
    expect(repository.current.id, 'blossom');
    await repository.close();
  });

  test('satın alma sonrası premium tema anında açılır', () async {
    final ThemeRepositoryImpl repository = build(
      preferences: InMemoryPreferencesStore(),
      rewards: InMemorySecureKeyValueStore(),
      now: () => base,
    );
    await repository.initialize();
    expect(repository.isUnlocked('blossom'), isFalse);

    await repository.setPurchasedThemeIds(<String>{'blossom'});
    expect(repository.isUnlocked('blossom'), isTrue);
    await repository.select('blossom');
    expect(repository.current.id, 'blossom');

    // Satın alma kaldırılırsa güvenli temaya dönülür.
    await repository.setPurchasedThemeIds(const <String>{});
    expect(repository.isUnlocked('blossom'), isFalse);
    expect(repository.current.id, 'midnight');
    await repository.close();
  });

  test('watchSelected anlık tema değişimini yayınlar', () async {
    final ThemeRepositoryImpl repository = build(
      preferences: InMemoryPreferencesStore(),
      rewards: InMemorySecureKeyValueStore(),
      now: () => base,
    );
    final Future<ThemeTokens> changed = repository.watchSelected().firstWhere(
      (ThemeTokens t) => t.id == 'dim',
    );
    await repository.select('dim');
    expect((await changed).id, 'dim');
    await repository.close();
  });
}
