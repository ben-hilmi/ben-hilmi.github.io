import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/domain/services/ad_timing.dart';

void main() {
  final DateTime now = DateTime.utc(2026, 11, 19, 12);

  test('yeni kurulumda kurulum anı yazılır ve 24 saat nezaket sürer', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final AdTiming timing = AdTiming(prefs, now: () => now);

    await timing.ensureInstallTimeRecorded();
    expect(
      await prefs.read(AdTiming.installKey),
      now.millisecondsSinceEpoch.toString(),
    );
    expect(await timing.isInstallGraceActive(), isTrue);
    expect(
      await timing.isInstallGraceActive(
        now.add(const Duration(hours: 23, minutes: 59)),
      ),
      isTrue,
    );
    expect(
      await timing.isInstallGraceActive(now.add(const Duration(hours: 24))),
      isFalse,
    );
  });

  test('mevcut kullanıcının nezaket süresi geçmiş sayılır', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore(
      <String, String>{'diary_entries': '[]'},
    );
    final AdTiming timing = AdTiming(prefs, now: () => now);

    await timing.ensureInstallTimeRecorded();
    final int installedAt = int.parse((await prefs.read(AdTiming.installKey))!);
    expect(
      installedAt,
      now.millisecondsSinceEpoch -
          AppConstants.nativeInstallGrace.inMilliseconds -
          1000,
    );
    expect(await timing.isInstallGraceActive(), isFalse);
  });

  test('kurulum anı bir kez yazılır, bozuk değer nezaketi kapatır', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final AdTiming timing = AdTiming(prefs, now: () => now);
    await timing.ensureInstallTimeRecorded();
    await timing.ensureInstallTimeRecorded(now.add(const Duration(days: 2)));
    expect(
      await prefs.read(AdTiming.installKey),
      now.millisecondsSinceEpoch.toString(),
    );

    await prefs.write(AdTiming.installKey, 'bozuk');
    expect(await timing.isInstallGraceActive(), isFalse);
  });

  test('son reklam zamanı kalıcı yazılır', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final AdTiming timing = AdTiming(prefs, now: () => now);
    await timing.saveLastAdShownTime();
    expect(
      await prefs.read(AdTiming.lastShownKey),
      now.millisecondsSinceEpoch.toString(),
    );

    final DateTime later = now.add(const Duration(minutes: 51));
    await timing.saveLastAdShownTime(later);
    expect(
      await prefs.read(AdTiming.lastShownKey),
      later.millisecondsSinceEpoch.toString(),
    );
    expect(timing.cacheMs, const Duration(minutes: 50));
    expect(timing.warmup, const Duration(seconds: 15));
  });

  test('günlük gösterim sayacı tek anahtarda kalıcı tutulur', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore();
    final AdTiming timing = AdTiming(prefs, now: () => now);

    expect(await timing.readShownCount(), 0);
    await timing.writeShownCount(1);
    expect(await prefs.read(AdTiming.shownCountKey), '2026-11-19:1');
    expect(await timing.readShownCount(), 1);

    final AdTiming nextDay = AdTiming(
      prefs,
      now: () => now.add(const Duration(days: 1)),
    );
    expect(await nextDay.readShownCount(), 0);
    await nextDay.writeShownCount(2);
    expect(await timing.readShownCount(), 0);
    expect(await nextDay.readShownCount(), 2);
  });

  test('bozuk sayaç değeri sıfır olarak okunur', () async {
    final InMemoryPreferencesStore prefs = InMemoryPreferencesStore(
      <String, String>{AdTiming.shownCountKey: 'bozuk'},
    );
    final AdTiming timing = AdTiming(prefs, now: () => now);
    expect(await timing.readShownCount(), 0);
  });
}
