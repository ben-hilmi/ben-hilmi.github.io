import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/domain/services/journal_reminders.dart';

import '../helpers/faz3_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'hatırlatıcı saatleri kayıtlı değerlerden okunur ve TimePicker ile güncellenir',
    (WidgetTester tester) async {
      final TestDefaultBinaryMessenger messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      JournalReminders.instance.enabled = true;
      final List<MethodCall> configureCalls = <MethodCall>[];
      messenger.setMockMethodCallHandler(JournalReminders.channel, (
        MethodCall call,
      ) async {
        if (call.method == 'notifications.configure') configureCalls.add(call);
        return null;
      });
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(JournalReminders.channel, null);
        JournalReminders.instance.enabled = false;
        JournalReminders.instance.setSchedule(ReminderSchedule.defaults);
      });

      final Faz3AppBundle bundle = buildFaz3App(language: 'en');
      await bundle.preferences.write(
        AppConstants.prefDailyReminderTime,
        '07:05',
      );
      await bundle.preferences.write(
        AppConstants.prefPastReminderTime,
        '21:30',
      );
      await tester.pumpWidget(bundle.app);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('deck_settings')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_page_scaffold')), findsOneWidget);

      final Finder daily = find.byKey(
        const Key('settings_daily_reminder_time'),
      );
      await tester.scrollUntilVisible(
        daily,
        80,
        scrollable: find.descendant(
          of: find.byKey(const Key('settings_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: daily, matching: find.text('07:05')),
        findsOneWidget,
      );
      final Finder past = find.byKey(const Key('settings_past_reminder_time'));
      await tester.scrollUntilVisible(
        past,
        80,
        scrollable: find.descendant(
          of: find.byKey(const Key('settings_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: past, matching: find.text('21:30')),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        daily,
        -80,
        scrollable: find.descendant(
          of: find.byKey(const Key('settings_scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(daily);
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);

      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      final Finder hour = find.descendant(
        of: find.bySemanticsLabel('Hour'),
        matching: find.byType(TextFormField),
      );
      final Finder minute = find.descendant(
        of: find.bySemanticsLabel('Minute'),
        matching: find.byType(TextFormField),
      );
      expect(hour, findsOneWidget);
      expect(minute, findsOneWidget);
      await tester.enterText(hour, '6');
      await tester.pump();
      await tester.enterText(minute, '45');
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(
        await bundle.preferences.read(AppConstants.prefDailyReminderTime),
        '06:45',
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('settings_daily_reminder_time')),
          matching: find.text('06:45'),
        ),
        findsOneWidget,
      );

      // onReminderTimesChanged ana ekranın native planı yeniden kurmasını sağlar.
      expect(configureCalls, isNotEmpty);
      final Map<Object?, Object?> args =
          configureCalls.last.arguments as Map<Object?, Object?>;
      final List<dynamic> plan =
          jsonDecode(args['plan']! as String) as List<dynamic>;
      expect((plan.first as Map<String, dynamic>)['hour'], 6);
      expect((plan.first as Map<String, dynamic>)['minute'], 45);
    },
  );

  testWidgets('TimePicker iptalinde kayıtlı saat korunur', (
    WidgetTester tester,
  ) async {
    final Faz3AppBundle bundle = buildFaz3App(language: 'en');
    await bundle.preferences.write(AppConstants.prefPastReminderTime, '21:30');
    await tester.pumpWidget(bundle.app);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('deck_settings')));
    await tester.pumpAndSettle();

    final Finder past = find.byKey(const Key('settings_past_reminder_time'));
    await tester.scrollUntilVisible(
      past,
      80,
      scrollable: find.descendant(
        of: find.byKey(const Key('settings_scroll')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(past);
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(
      await bundle.preferences.read(AppConstants.prefPastReminderTime),
      '21:30',
    );
  });
}
