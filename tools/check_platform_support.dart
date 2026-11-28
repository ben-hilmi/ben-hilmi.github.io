import 'dart:io';

import 'package:crypto/crypto.dart';

/// Platform destek matrisi ile gerçek yapılandırmanın tutarlılığını korur.
///
/// Windows'ta reklam, satın alma ve legacy migrasyon çalışmaz; SQLite ise
/// `sqflite_common_ffi` ile çalışır. iOS'ta gerekli plugin kayıtları, izinler
/// ve dağıtım hedefi (Podfile + Xcode) birebir eşleşmelidir. Bu kapı olmadan
/// "destekleniyor" iddiası sessizce yanlış hale gelebilir.
const String kWindowsUnsupportedMarker =
    'Windows için reklam, satın alma ve migrasyon çalışmaz';

const List<String> kWindowsUnsupportedPlugins = <String>[
  'sqflite',
  'webview',
  'google_mobile_ads',
  'in_app_purchase',
];

const List<String> kIosRequiredPluginSymbols = <String>[
  'SqflitePlugin',
  'WebViewFlutterPlugin',
  'FLTGoogleMobileAdsPlugin',
  'InAppPurchasePlugin',
  'FlutterSecureStorageDarwinPlugin',
  'LocalAuthPlugin',
];

const List<String> kIosRequiredPlistKeys = <String>[
  'GADApplicationIdentifier',
  'NSFaceIDUsageDescription',
  'NSUserTrackingUsageDescription',
  'NSPhotoLibraryUsageDescription',
];

/// Android launch/locale/izin yapılandırması sessizce geri düşmesin.
const List<String> kAndroidRequiredManifestMarkers = <String>[
  'android:localeConfig="@xml/locales_config"',
  'android:label="@string/app_name"',
];

const List<String> kAndroidRequiredMainActivityMarkers = <String>[
  'installSplashScreen()',
];

const List<String> kAndroidRequiredServiceMarkers = <String>[
  'memoria_daily_reminders',
  'memoria_past_reminders',
  'createChannels(activity.applicationContext)',
  '"locale.set"',
  // API doğrulaması: `LocaleListCompat.forLanguageTag` diye bir yöntem yok;
  // Kotlin derlemesi yerel build'de bu yüzden kırılmıştı.
  'LocaleListCompat.create(Locale.forLanguageTag(',
  'import java.util.Locale',
  '"notifications.openSettings"',
  'shouldShowRequestPermissionRationale',
  // A6 — plan saatleri native alarma taşınmadan saat tercihi işlemez kalmasın.
  'optInt("hour"',
  'optInt("minute"',
  'nextDaily(hour, minute)',
  'localTime(item.getString("day"), hour, minute)',
];

const List<String> kAndroidLocalizedStrings = <String>[
  'tr',
  'de',
  'ja',
  'ko',
  'zh',
  'pt',
];

/// A7 — adaptive ikonda tek background ve şeffaf foreground zorunlu.
const List<String> kAndroidAdaptiveIconFiles = <String>[
  'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
  'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml',
];

const List<String> kAndroidLauncherDensities = <String>[
  'mdpi',
  'hdpi',
  'xhdpi',
  'xxhdpi',
  'xxxhdpi',
];

String _sha256(File file) => sha256.convert(file.readAsBytesSync()).toString();

void _fail(String message) {
  stderr.writeln('Platform support check failed: $message');
  exit(1);
}

String _read(String path) {
  final File file = File(path);
  if (!file.existsSync()) _fail('$path bulunamadı.');
  return file.readAsStringSync();
}

void main() {
  final String docText = _read('docs/SUPPORTED_PLATFORMS.md');
  if (!docText.contains(kWindowsUnsupportedMarker)) {
    _fail('Windows destek dışı uyarısı dokümandan kaldırılmış.');
  }

  final String windowsRegistrant = _read(
    'windows/flutter/generated_plugin_registrant.cc',
  ).toLowerCase();
  for (final String plugin in kWindowsUnsupportedPlugins) {
    if (windowsRegistrant.contains(plugin)) {
      _fail(
        'Windows kayıtları "$plugin" içeriyor. FFI/no-op tasarımı ve destek '
        'matrisi güncellenmeden bu değişiklik kabul edilemez.',
      );
    }
  }

  final String androidManifest = _read(
    'android/app/src/main/AndroidManifest.xml',
  );
  for (final String marker in kAndroidRequiredManifestMarkers) {
    if (!androidManifest.contains(marker)) {
      _fail('AndroidManifest.xml içinde "$marker" eksik.');
    }
  }
  final String mainActivity = _read(
    'android/app/src/main/kotlin/com/memoriacards/app/MainActivity.kt',
  );
  for (final String marker in kAndroidRequiredMainActivityMarkers) {
    if (!mainActivity.contains(marker)) {
      _fail('MainActivity.kt içinde "$marker" eksik.');
    }
  }
  final String services = _read(
    'android/app/src/main/kotlin/com/memoriacards/app/MemoriaServices.kt',
  );
  for (final String marker in kAndroidRequiredServiceMarkers) {
    if (!services.contains(marker)) {
      _fail('MemoriaServices.kt içinde "$marker" eksik.');
    }
  }
  final String gradle = _read('android/app/build.gradle');
  if (!gradle.contains('androidx.core:core-splashscreen:1.0.1') ||
      !gradle.contains('androidx.appcompat:appcompat:1.7.1')) {
    _fail('Android splash/locale bağımlılıkları build.gradle içinde eksik.');
  }
  final String styles = _read('android/app/src/main/res/values/styles.xml');
  if (!styles.contains('postSplashScreenTheme')) {
    _fail('LaunchTheme postSplashScreenTheme tanımlamıyor.');
  }
  if (!_read('android/app/src/main/res/drawable/ic_splash_memoria.xml')
      .contains('<vector')) {
    _fail('API 31+ splash vektör ikonu eksik.');
  }

  // A7 — foreground'un içine gömülü opak kare geri gelmesin; round dosyası
  // karenin birebir kopyası olmasın. Piksel düzeyindeki şeffaflık denetimi
  // `test/unit/launcher_icons_test.dart` içinde yapılır.
  for (final String icon in kAndroidAdaptiveIconFiles) {
    final String text = _read(icon);
    if (!text.contains('@color/ic_launcher_background') ||
        !text.contains('@mipmap/ic_launcher_foreground')) {
      _fail('$icon foreground/background ayrımı bozulmuş.');
    }
  }
  for (final String density in kAndroidLauncherDensities) {
    final String base = 'android/app/src/main/res/mipmap-$density';
    final File square = File('$base/ic_launcher.png');
    final File round = File('$base/ic_launcher_round.png');
    final File foreground = File('$base/ic_launcher_foreground.png');
    if (!square.existsSync() ||
        !round.existsSync() ||
        !foreground.existsSync()) {
      _fail('mipmap-$density launcher varlıklarından biri eksik.');
    }
    if (_sha256(square) == _sha256(round)) {
      _fail('mipmap-$density round ikon kare ile aynı (A7 regresyonu).');
    }
    // PNG IHDR: bayt 25 renk tipi; 6 = RGBA (alfa kanalı).
    if (foreground.readAsBytesSync()[25] != 6) {
      _fail('mipmap-$density foreground RGBA (şeffaf) olmalı.');
    }
  }
  if (!_read('android/app/src/main/res/xml/locales_config.xml')
      .contains('<locale android:name="tr" />')) {
    _fail('Per-app locale yapılandırması eksik.');
  }
  final String defaultStrings = _read(
    'android/app/src/main/res/values/strings.xml',
  );
  for (final String key in <String>[
    'app_name',
    'notification_channel_daily',
    'notification_channel_past',
  ]) {
    if (!defaultStrings.contains('name="$key"')) {
      _fail('values/strings.xml içinde "$key" eksik.');
    }
  }
  for (final String locale in kAndroidLocalizedStrings) {
    final String localized = _read(
      'android/app/src/main/res/values-$locale/strings.xml',
    );
    if (!localized.contains('name="notification_channel_daily"')) {
      _fail('values-$locale/strings.xml bildirim kanalı çevirisi eksik.');
    }
  }

  final String iosRegistrant = _read('ios/Runner/GeneratedPluginRegistrant.m');
  for (final String symbol in kIosRequiredPluginSymbols) {
    if (!iosRegistrant.contains(symbol)) {
      _fail('iOS plugin kayıtlarında "$symbol" eksik.');
    }
  }

  final String plist = _read('ios/Runner/Info.plist');
  for (final String key in kIosRequiredPlistKeys) {
    if (!plist.contains('<key>$key</key>')) {
      _fail('ios/Runner/Info.plist içinde "$key" izni/anahtarı eksik.');
    }
  }

  final String podfile = _read('ios/Podfile');
  if (!podfile.contains("platform :ios, '13.0'")) {
    _fail('Podfile iOS dağıtım hedefi 13.0 olmalı.');
  }
  final String project = _read('ios/Runner.xcodeproj/project.pbxproj');
  if (!project.contains('IPHONEOS_DEPLOYMENT_TARGET = 13.0;')) {
    _fail('Xcode dağıtım hedefi Podfile ile aynı olmalı (13.0).');
  }

  stdout.writeln(
    'Platform support OK — Windows: SQLite FFI + no-op, iOS: plugin/izin/SDK tutarlı.',
  );
}
