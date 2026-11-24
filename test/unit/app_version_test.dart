import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';

/// Sürüm numarası iki yerde tutulur: `pubspec.yaml` ve
/// [AppConstants.appVersion]. Bu test ikisinin sessizce ayrışmasını engeller.
///
/// `flutter test` çalışma dizini paket köküdür; bu yüzden göreli yol güvenlidir.
void main() {
  test('AppConstants.appVersion pubspec.yaml sürümüyle aynı', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    final RegExpMatch? match = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)\+',
      multiLine: true,
    ).firstMatch(pubspec);

    expect(match, isNotNull, reason: 'pubspec.yaml içinde version bulunamadı');
    expect(
      AppConstants.appVersion,
      match!.group(1),
      reason: 'pubspec.yaml sürümü ile AppConstants.appVersion ayrışmış',
    );
  });

  test('AppConstants.applicationId build.gradle ile aynı', () {
    final String gradle = File('android/app/build.gradle').readAsStringSync();
    final RegExpMatch? match = RegExp(r'applicationId\s*=\s*"([^"]+)"')
        .firstMatch(gradle);

    expect(
      match,
      isNotNull,
      reason: 'android/app/build.gradle içinde applicationId bulunamadı',
    );
    expect(
      AppConstants.applicationId,
      match!.group(1),
      reason: 'Play Store paket kimliği iki kaynakta ayrışmış',
    );
  });
}
