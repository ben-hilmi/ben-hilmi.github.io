import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/domain/services/journal_reminders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('A6 — ReminderSchedule', () {
    test('fromRaw geçerli HH:mm değerlerini okur', () {
      final ReminderSchedule schedule = ReminderSchedule.fromRaw(
        daily: '07:05',
        past: '21:30',
      );

      expect(schedule.dailyHour, 7);
      expect(schedule.dailyMinute, 5);
      expect(schedule.pastHour, 21);
      expect(schedule.pastMinute, 30);
      expect(
        ReminderSchedule.format(schedule.dailyHour, schedule.dailyMinute),
        '07:05',
      );
      expect(
        ReminderSchedule.format(schedule.pastHour, schedule.pastMinute),
        '21:30',
      );
    });

    test('fromRaw eksik ve sınır dışı değerleri varsayılana düşürür', () {
      final ReminderSchedule invalid = ReminderSchedule.fromRaw(
        daily: '25:99',
        past: 'not-a-time',
      );
      expect(invalid.dailyHour, 18);
      expect(invalid.dailyMinute, 0);
      expect(invalid.pastHour, 11);
      expect(invalid.pastMinute, 0);

      final ReminderSchedule missing = ReminderSchedule.fromRaw(
        daily: null,
        past: null,
      );
      expect(missing.dailyHour, 18);
      expect(missing.pastHour, 11);

      // Tercih anahtarlarının varsayılan metinleri domain programıyla aynı.
      expect(
        ReminderSchedule.format(missing.dailyHour, missing.dailyMinute),
        AppConstants.defaultDailyReminderTime,
      );
      expect(
        ReminderSchedule.format(missing.pastHour, missing.pastMinute),
        AppConstants.defaultPastReminderTime,
      );
    });
  });

  group('A6 — buildPlan', () {
    const ReminderSchedule chosen = ReminderSchedule(
      dailyHour: 7,
      dailyMinute: 5,
      pastHour: 21,
      pastMinute: 30,
    );

    test('günlük ve geçmiş plan girdileri kullanıcı saatini taşır', () {
      final List<Map<String, Object?>> plan = JournalReminders.buildPlan(
        <String, List<JournalEntry>>{
          '2025-11-28': <JournalEntry>[
            const JournalEntry(id: 'e1', time: '12:00', text: 'Not'),
          ],
        },
        'tr',
        false,
        now: DateTime(2026, 11, 28, 9),
        schedule: chosen,
      );

      expect(plan.first['daily'], isTrue);
      expect(plan.first['hour'], 7);
      expect(plan.first['minute'], 5);

      final Map<String, Object?> past = plan.firstWhere(
        (Map<String, Object?> item) => item['daily'] == false,
      );
      expect(past['day'], '2026-11-28');
      expect(past['hour'], 21);
      expect(past['minute'], 30);
    });

    test('geçmiş anı seçilen saate göre aynı gün hâlâ planlanır', () {
      final List<Map<String, Object?>> plan = JournalReminders.buildPlan(
        <String, List<JournalEntry>>{
          '2025-11-28': <JournalEntry>[
            const JournalEntry(id: 'e1', time: '12:00', text: 'Not'),
          ],
        },
        'tr',
        false,
        now: DateTime(2026, 11, 28, 19, 30),
        schedule: chosen,
      );

      expect(
        plan.any(
          (Map<String, Object?> item) =>
              item['daily'] == false && item['day'] == '2026-11-28',
        ),
        isTrue,
      );
    });
  });

  test('setSchedule sonrası configure planı yeni saatlerle gönderir', () async {
    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(JournalReminders.channel, null);
      JournalReminders.instance.enabled = false;
      JournalReminders.instance.setSchedule(ReminderSchedule.defaults);
    });

    JournalReminders.instance.enabled = true;
    JournalReminders.instance.setSchedule(
      const ReminderSchedule(
        dailyHour: 6,
        dailyMinute: 45,
        pastHour: 9,
        pastMinute: 15,
      ),
    );
    MethodCall? captured;
    messenger.setMockMethodCallHandler(JournalReminders.channel, (
      MethodCall call,
    ) async {
      captured = call;
      return null;
    });

    await JournalReminders.instance.configure(
      <String, List<JournalEntry>>{},
      'tr',
      false,
    );

    expect(captured?.method, 'notifications.configure');
    final Map<Object?, Object?> args =
        (captured!.arguments as Map<Object?, Object?>?)!;
    final List<dynamic> plan =
        jsonDecode(args['plan']! as String) as List<dynamic>;
    expect((plan.first as Map<String, dynamic>)['hour'], 6);
    expect((plan.first as Map<String, dynamic>)['minute'], 45);
  });
}
