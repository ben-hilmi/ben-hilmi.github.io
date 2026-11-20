import '../../core/constants/app_constants.dart';
import '../../data/datasources/preferences.dart';

/// Vite `adTiming.js` birebir Dart portu.
///
/// İlk kurulum nezaketi (24 saat), reklam önbellek süresi (50 dk) ve son
/// gösterim zamanı `PreferencesStore` üzerinden kalıcı tutulur.
class AdTiming {
  AdTiming(this._prefs, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final PreferencesStore _prefs;
  final DateTime Function() _now;

  static const String installKey = 'memoria_installed_at';
  static const String lastShownKey = 'memoria_last_ad_shown';

  /// Eski kullanıcı verisinin varlığını gösteren anahtarlar.
  static const List<String> _legacyKeys = <String>[
    lastShownKey,
    'diary_entries',
    'memoria_entries_v2',
    'diary_pin_hash',
    'diary_pin',
  ];

  Duration get installGrace => AppConstants.nativeInstallGrace;
  Duration get cacheMs => AppConstants.nativeCacheExpiry;
  Duration get warmup => AppConstants.nativeWarmup;

  Future<int> _installTime() async {
    final String? saved = await _prefs.read(installKey);
    if (saved == null) return 0;
    return int.tryParse(saved) ?? 0;
  }

  /// Vite `ensureInstallTimeRecorded`.
  Future<void> ensureInstallTimeRecorded([DateTime? at]) async {
    final DateTime now = at ?? _now();
    if (await _prefs.read(installKey) != null) return;
    bool hasLegacyData = false;
    for (final String key in _legacyKeys) {
      if (await _prefs.read(key) != null) {
        hasLegacyData = true;
        break;
      }
    }
    final int value = hasLegacyData
        ? now.millisecondsSinceEpoch - installGrace.inMilliseconds - 1000
        : now.millisecondsSinceEpoch;
    await _prefs.write(installKey, value.toString());
  }

  /// Vite `isInstallGraceActive`.
  Future<bool> isInstallGraceActive([DateTime? at]) async {
    final int installedAt = await _installTime();
    if (installedAt == 0) return false;
    final DateTime now = at ?? _now();
    return now.millisecondsSinceEpoch <
        installedAt + installGrace.inMilliseconds;
  }

  /// Vite `saveLastAdShownTime`.
  Future<void> saveLastAdShownTime([DateTime? at]) async {
    final DateTime now = at ?? _now();
    await _prefs.write(lastShownKey, now.millisecondsSinceEpoch.toString());
  }
}
