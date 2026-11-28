import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/domain/services/journal_reminders.dart';
import 'package:memoria_flutter/domain/services/platform_locale.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(
      const MethodChannel(PlatformLocale.channelName),
      null,
    );
    messenger.setMockMethodCallHandler(JournalReminders.channel, null);
    JournalReminders.instance.enabled = false;
  });

  test('PlatformLocale Android dil değişimini native köprüye iletir', () async {
    final List<MethodCall> calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(
      const MethodChannel(PlatformLocale.channelName),
      (MethodCall call) async {
        calls.add(call);
        return null;
      },
    );

    await PlatformLocale.setLanguage('de');

    expect(calls, hasLength(1));
    expect(calls.single.method, 'locale.set');
    expect(calls.single.arguments, <String, Object>{'language': 'de'});
  });

  test('PlatformLocale native hata halinde Flutter akışını bozmaz', () async {
    messenger.setMockMethodCallHandler(
      const MethodChannel(PlatformLocale.channelName),
      (MethodCall call) async => throw PlatformException(code: 'NO_LOCALE'),
    );

    await expectLater(PlatformLocale.setLanguage('tr'), completes);
  });

  test('hatırlatıcı izni gerekçe gerektirir, sonrasında izin alınır', () async {
    JournalReminders.instance.enabled = true;
    final List<MethodCall> calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(JournalReminders.channel, (
      MethodCall call,
    ) async {
      calls.add(call);
      if (call.method == 'notifications.permission') {
        return <String, Object>{'granted': false};
      }
      if (call.method == 'notifications.requestPermission') {
        final bool force =
            (call.arguments as Map<Object?, Object?>)['force'] as bool? ??
            false;
        return force
            ? <String, Object>{'granted': true, 'prompted': true}
            : <String, Object>{
                'granted': false,
                'prompted': false,
                'rationale': true,
              };
      }
      return null;
    });

    final bool first = await JournalReminders.instance
        .requestPermissionAfterSave();
    expect(first, isFalse);
    expect(
      JournalReminders.instance.lastPermissionOutcome,
      ReminderPermissionOutcome.rationale,
    );

    final bool second = await JournalReminders.instance
        .requestPermissionAgain();
    expect(second, isTrue);
    expect(
      JournalReminders.instance.lastPermissionOutcome,
      ReminderPermissionOutcome.granted,
    );
    expect(
      calls.where(
        (MethodCall call) => call.method == 'notifications.requestPermission',
      ),
      hasLength(2),
    );
    expect(calls.last.arguments, <String, Object>{'force': true});
  });

  test('kalıcı ret ayarlar bağlantısını açar', () async {
    JournalReminders.instance.enabled = true;
    final List<MethodCall> calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(JournalReminders.channel, (
      MethodCall call,
    ) async {
      calls.add(call);
      if (call.method == 'notifications.permission') {
        return <String, Object>{'granted': false};
      }
      if (call.method == 'notifications.openSettings') {
        return true;
      }
      return <String, Object>{
        'granted': false,
        'prompted': false,
        'permanentlyDenied': true,
      };
    });

    await JournalReminders.instance.requestPermissionAgain();
    expect(
      JournalReminders.instance.lastPermissionOutcome,
      ReminderPermissionOutcome.permanentlyDenied,
    );

    final bool opened = await JournalReminders.instance
        .openNotificationSettings();
    expect(opened, isTrue);
    expect(calls.last.method, 'notifications.openSettings');
  });
}
