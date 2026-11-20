import '../../core/constants/app_constants.dart';
import '../../core/crypto/key_manager.dart';
import '../datasources/local_database.dart';
import '../datasources/preferences.dart';
import 'legacy_bridge.dart';
import 'legacy_migration_service.dart';

/// Sürümlü, sıralı ve tekrar güvenli veri geçişleri için tek kayıt.
///
/// Mevcut `LegacyMigrationService` davranışı değiştirilmez; yalnızca bir
/// adım olarak kaydedilir. Yeni geçişler buraya eklenir ve kendi bayrağıyla
/// izlenir. Başarısız adımda bayrak yazılmaz, sonraki açılışta tekrar denenir.
abstract interface class MigrationStep {
  /// Kararlı kimlik (pref anahtarında kullanılır).
  String get id;

  /// Aynı kimlik için şema sürümü.
  int get version;

  Future<MigrationResult> run();

  String get flagKey => 'memoria_migration_${id}_v$version';
}

class MigrationRegistry {
  const MigrationRegistry(this.preferences, this.steps);

  final PreferencesStore preferences;
  final List<MigrationStep> steps;

  Future<List<MigrationResult>> runPending() async {
    final List<MigrationResult> results = <MigrationResult>[];
    for (final MigrationStep step in steps) {
      if (await preferences.read(step.flagKey) == 'true') continue;
      final MigrationResult result = await step.run();
      if (result.isSuccess) {
        await preferences.write(step.flagKey, 'true');
      }
      results.add(result);
    }
    return results;
  }
}

/// v120 → Flutter geçişini registry'ye bağlayan ince adaptör.
class LegacyMigrationStep implements MigrationStep {
  const LegacyMigrationStep(this.service);

  final LegacyMigrationService service;

  @override
  String get id => 'v120_legacy';

  @override
  int get version => 1;

  /// Mevcut servis kendi bayrağını (`prefMigratedV3`) yönetir; registry
  /// bayrağı yalnızca gözlemlenebilirlik içindir.
  @override
  String get flagKey => AppConstants.prefMigratedV3;

  @override
  Future<MigrationResult> run() => service.run();
}

/// Üretim bağımlılıklarını tek noktada kurar.
MigrationRegistry createDefaultMigrationRegistry({
  required LegacyBridge bridge,
  required PreferencesStore preferences,
  required DayStore dayStore,
  required KeyManager keyManager,
}) {
  return MigrationRegistry(
    preferences,
    <MigrationStep>[
      LegacyMigrationStep(
        LegacyMigrationService(
          bridge: bridge,
          preferences: preferences,
          dayStore: dayStore,
          keyManager: keyManager,
        ),
      ),
    ],
  );
}
