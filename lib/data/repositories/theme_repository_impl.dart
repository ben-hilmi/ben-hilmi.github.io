import 'dart:async';

import '../../core/constants/app_constants.dart';
import '../../core/constants/theme_tokens.dart';
import '../../data/datasources/preferences.dart';
import '../../data/datasources/secure_storage.dart';
import '../../domain/repositories/theme_repository.dart';

/// Seçili temayı tercihlerde, ödüllü erişim sürelerini güvenli depolamada tutar.
///
/// Yayınlanan AAB `memoria_sage_reward_until_v1` ve
/// `memoria_blossom_reward_until_v1` anahtarlarını kullanır; ödül süreleri
/// tema başınadır. Eski tek anahtarlı (`memoria_theme_reward_until`) kayıtlar
/// geriye dönük uyumluluk için tüm premium temalara uygulanır.
class ThemeRepositoryImpl implements ThemeRepository {
  ThemeRepositoryImpl({
    required this.preferences,
    required this.rewards,
    Set<String> purchasedThemeIds = const <String>{},
    DateTime Function()? now,
  })  : _purchased = Set<String>.from(purchasedThemeIds),
        _now = now ?? DateTime.now {
    _initFuture = _load();
    _controller = StreamController<ThemeTokens>.broadcast(
      onListen: () async {
        await _initFuture;
        _emit();
      },
    );
  }

  final PreferencesStore preferences;
  final SecureKeyValueStore rewards;
  final Set<String> _purchased;
  final DateTime Function() _now;

  late final Future<void> _initFuture;
  late final StreamController<ThemeTokens> _controller;

  ThemeTokens _current = AppThemes.midnight;
  final Map<String, DateTime> _rewardUntilByTheme = <String, DateTime>{};
  bool _initialized = false;

  @override
  ThemeTokens get current => _current;

  /// Tema başına ödüllerin en geç bitiş zamanı (geri uyumluluk/getter).
  @override
  DateTime? get rewardUntil {
    DateTime? latest;
    for (final MapEntry<String, DateTime> entry
        in _rewardUntilByTheme.entries) {
      final DateTime until = entry.value;
      if (latest == null || until.isAfter(latest)) latest = until;
    }
    return latest;
  }

  @override
  DateTime? rewardUntilFor(String id) => _rewardUntilByTheme[id];

  @override
  Set<String> get purchasedThemeIds => Set<String>.from(_purchased);

  @override
  Stream<ThemeTokens> watchSelected() => _controller.stream;

  Future<void> initialize() => _initFuture;

  Future<void> _load() async {
    if (_initialized) return;
    for (final String key in AppConstants.prefRewardUntilKeys) {
      final String? storedUntil = await rewards.read(key);
      if (storedUntil == null) continue;
      final int? millis = int.tryParse(storedUntil);
      if (millis == null) continue;
      final DateTime until = DateTime.fromMillisecondsSinceEpoch(millis);
      final String? themeId = AppConstants.themeIdForRewardKey(key);
      if (themeId == null) {
        // Eski tek anahtar: tüm premium temalara uygulanır.
        for (final String id in AppConstants.premiumThemeIds) {
          _rewardUntilByTheme[id] = until;
        }
      } else {
        _rewardUntilByTheme[themeId] = until;
      }
    }

    final String? storedTheme = await preferences.read(AppConstants.prefTheme);
    final ThemeTokens resolved = AppThemes.byId(_migrateThemeId(storedTheme));
    _current = isUnlocked(resolved.id) ? resolved : AppThemes.midnight;
    _initialized = true;
  }

  /// Flutter'ın ilk sürümlerindeki yanlış tema kimliklerini AAB kimliklerine çevirir.
  static String _migrateThemeId(String? id) => switch (id) {
        'pistachio' => 'sage',
        'rose' => 'blossom',
        null => AppConstants.defaultThemeId,
        _ => id,
      };

  @override
  Future<void> select(String id) async {
    await _initFuture;
    final ThemeTokens theme = AppThemes.byId(_migrateThemeId(id));
    if (!isUnlocked(theme.id)) {
      throw StateError('Theme ${theme.id} is locked');
    }
    if (_current.id == theme.id) return;
    _current = theme;
    await preferences.write(AppConstants.prefTheme, theme.id);
    _emit();
  }

  @override
  bool isPremium(String id) => AppConstants.premiumThemeIds.contains(id);

  @override
  bool isUnlocked(String id) {
    if (!isPremium(id)) return true;
    if (_purchased.contains(id)) return true;
    final DateTime? until = _rewardUntilByTheme[id];
    return until != null && _now().isBefore(until);
  }

  @override
  Future<void> setPurchasedThemeIds(Set<String> ids) async {
    await _initFuture;
    _purchased
      ..clear()
      ..addAll(ids);
    if (isPremium(_current.id) && !isUnlocked(_current.id)) {
      _current = AppThemes.midnight;
      await preferences.write(AppConstants.prefTheme, _current.id);
    }
    _emit();
  }

  @override
  Future<void> grantRewardedAccess(String id, {DateTime? now}) async {
    await _initFuture;
    final String themeId = _migrateThemeId(id);
    // Vite `sageRewardTiming.js:18-23` / `blossomRewardTiming.js:18-23`:
    // yeni ödül mevcut sürenin üzerine eklenir (stacking), sıfırlamaz.
    final DateTime current = now ?? _now();
    final DateTime? existing = _rewardUntilByTheme[themeId];
    final DateTime base =
        existing != null && existing.isAfter(current) ? existing : current;
    final DateTime until = base.add(AppConstants.rewardedThemeDuration);
    _rewardUntilByTheme[themeId] = until;
    await rewards.write(
      AppConstants.rewardKeyForTheme(themeId),
      until.millisecondsSinceEpoch.toString(),
    );
    _emit();
  }

  @override
  Future<void> close() async {
    if (!_controller.isClosed) await _controller.close();
  }

  void _emit() {
    if (!_controller.isClosed) _controller.add(_current);
  }
}
