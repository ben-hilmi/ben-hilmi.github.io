import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/v120_copy.dart';
import '../../core/utils/date_utils.dart';
import '../../data/models/journal_entry.dart';

class ReminderNavigation {
  const ReminderNavigation(this.dateKey, this.entryId);
  final String dateKey;
  final String? entryId;
}

/// A6 — günlük ve geçmiş anı bildirimlerinin kullanıcı saatleri.
class ReminderSchedule {
  const ReminderSchedule({
    this.dailyHour = 18,
    this.dailyMinute = 0,
    this.pastHour = 11,
    this.pastMinute = 0,
  });

  final int dailyHour;
  final int dailyMinute;
  final int pastHour;
  final int pastMinute;

  static const ReminderSchedule defaults = ReminderSchedule();

  factory ReminderSchedule.fromRaw({
    required String? daily,
    required String? past,
  }) {
    final List<int> dailyParts = _parse(daily, const <int>[18, 0]);
    final List<int> pastParts = _parse(past, const <int>[11, 0]);
    return ReminderSchedule(
      dailyHour: dailyParts.first,
      dailyMinute: dailyParts.last,
      pastHour: pastParts.first,
      pastMinute: pastParts.last,
    );
  }

  static String format(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  static List<int> _parse(String? raw, List<int> fallback) {
    if (raw == null) return fallback;
    final List<String> parts = raw.split(':');
    if (parts.length != 2) return fallback;
    final int? hour = int.tryParse(parts.first);
    final int? minute = int.tryParse(parts.last);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return fallback;
    }
    return <int>[hour, minute];
  }
}

/// Bildirim izni akışının sonucu. UI yalnızca açıklama gerektiğinde
/// kullanıcıya bir connector gösterir.
enum ReminderPermissionOutcome {
  unavailable,
  granted,
  prompted,
  rationale,
  permanentlyDenied,
  denied,
}

/// Local native reminders. No note, identifier or plan leaves the device.
class JournalReminders {
  JournalReminders._();
  static final JournalReminders instance = JournalReminders._();
  static const MethodChannel channel = MethodChannel(
    'com.memoriacards.app/platform',
  );
  bool enabled = false;
  bool _permissionAttempted = false;
  bool _initialized = false;
  ReminderPermissionOutcome lastPermissionOutcome =
      ReminderPermissionOutcome.unavailable;
  final StreamController<ReminderNavigation> _opened =
      StreamController<ReminderNavigation>.broadcast();
  ReminderNavigation? _pending;
  Future<void> _queue = Future<void>.value();
  int _privacyGeneration = 0;

  /// A6 — ayarlardan seçilen günlük/geçmiş saatleri. `configure` her çağrıda
  /// bu programı okur; saat değişince ana ekran planı yeniden kurar.
  ReminderSchedule _schedule = ReminderSchedule.defaults;

  bool get supported =>
      enabled && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Stream<ReminderNavigation> get opened => _opened.stream;
  ReminderNavigation? takePending() {
    final ReminderNavigation? event = _pending;
    _pending = null;
    return event;
  }

  Future<void> initialize() async {
    if (!supported || _initialized) return;
    _initialized = true;
    channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'notifications.open') _accept(call.arguments);
    });
    try {
      _accept(
        await channel.invokeMapMethod<String, dynamic>('notifications.launch'),
      );
    } on PlatformException {
      // The live handler can still open reminders later.
    } on MissingPluginException {
      // The platform bridge is unavailable in this host.
    }
  }

  void _accept(dynamic raw) {
    if (raw is! Map) return;
    final String date =
        raw['date'] is String && (raw['date'] as String).isNotEmpty
        ? raw['date'] as String
        : JournalDateUtils.todayKey();
    if (DateTime.tryParse(date) == null) return;
    final String? entryId =
        raw['entryId'] is String && (raw['entryId'] as String).isNotEmpty
        ? raw['entryId'] as String
        : null;
    _pending = ReminderNavigation(date, entryId);
    _opened.add(_pending!);
  }

  Future<bool> requestPermissionAfterSave() async {
    if (!supported) {
      lastPermissionOutcome = ReminderPermissionOutcome.unavailable;
      return false;
    }
    if (_permissionAttempted) return false;
    try {
      final Map<String, dynamic>? current = await channel
          .invokeMapMethod<String, dynamic>('notifications.permission');
      if (current?['granted'] == true) {
        lastPermissionOutcome = ReminderPermissionOutcome.granted;
        return false;
      }
      _permissionAttempted = true;
      final Map<String, dynamic>? response = await channel
          .invokeMapMethod<String, dynamic>(
            'notifications.requestPermission',
            <String, Object>{'force': false},
          );
      return _recordPermissionResponse(response);
    } on PlatformException {
      lastPermissionOutcome = ReminderPermissionOutcome.denied;
      return false;
    } on MissingPluginException {
      lastPermissionOutcome = ReminderPermissionOutcome.unavailable;
      return false;
    }
  }

  /// Kullanıcı açıklamayı okuyup izin verdiğinde veya ayarlardan izin
  /// açtığında çağrılır; ilk deneme kilidini aşar.
  Future<bool> requestPermissionAgain() async {
    if (!supported) return false;
    try {
      final Map<String, dynamic>? response = await channel
          .invokeMapMethod<String, dynamic>(
            'notifications.requestPermission',
            <String, Object>{'force': true},
          );
      return _recordPermissionResponse(response);
    } on PlatformException {
      lastPermissionOutcome = ReminderPermissionOutcome.denied;
      return false;
    } on MissingPluginException {
      lastPermissionOutcome = ReminderPermissionOutcome.unavailable;
      return false;
    }
  }

  Future<bool> openNotificationSettings() async {
    if (!supported) return false;
    try {
      return await channel.invokeMethod<bool>('notifications.openSettings') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  bool _recordPermissionResponse(Map<String, dynamic>? response) {
    if (response?['granted'] == true) {
      lastPermissionOutcome = ReminderPermissionOutcome.granted;
    } else if (response?['permanentlyDenied'] == true) {
      lastPermissionOutcome = ReminderPermissionOutcome.permanentlyDenied;
    } else if (response?['rationale'] == true) {
      lastPermissionOutcome = ReminderPermissionOutcome.rationale;
    } else if (response?['prompted'] == true) {
      lastPermissionOutcome = ReminderPermissionOutcome.prompted;
    } else {
      lastPermissionOutcome = ReminderPermissionOutcome.denied;
    }
    return response?['prompted'] == true;
  }

  Future<void> setPrivacy(bool redact) async {
    if (!supported) return;
    ++_privacyGeneration;
    try {
      await channel.invokeMethod<void>(
        'notifications.privacy',
        <String, Object>{'redact': redact},
      );
    } on MissingPluginException {
      // This host does not provide a native reminder service.
    }
  }

  /// Saat tercihi değiştiğinde çağrılır; sonraki `configure` planı yeni
  /// saatlerle üretir. Native çağrı yapılmaz, mevcut alarmlar korunur.
  void setSchedule(ReminderSchedule schedule) {
    _schedule = schedule;
  }

  Future<void> configure(JournalEntries entries, String language, bool redact) {
    if (!supported) return Future<void>.value();
    final List<Map<String, Object?>> plan = buildPlan(
      entries,
      language,
      redact,
      schedule: _schedule,
    );
    final int generation = _privacyGeneration;
    _queue = _queue
        .then((_) async {
          if (generation != _privacyGeneration) return;
          await channel.invokeMethod<void>(
            'notifications.configure',
            <String, Object>{'plan': jsonEncode(plan), 'redact': redact},
          );
        })
        .catchError((Object _) {});
    return _queue;
  }

  static List<Map<String, Object?>> buildPlan(
    JournalEntries entries,
    String language,
    bool redact, {
    DateTime? now,
    ReminderSchedule schedule = ReminderSchedule.defaults,
  }) {
    final DateTime current = now ?? DateTime.now();
    final V120Copy copy = V120Copy(language);
    final List<Map<String, Object?>> plan = <Map<String, Object?>>[
      <String, Object?>{
        'id': 1001,
        'daily': true,
        'hour': schedule.dailyHour,
        'minute': schedule.dailyMinute,
        'title': copy.reminderTitle,
        'body': copy.reminderBody,
        'privateBody': copy.reminderBody,
      },
    ];
    for (int i = 0; i < 30; i++) {
      final DateTime day = DateTime(
        current.year,
        current.month,
        current.day + i,
        schedule.pastHour,
        schedule.pastMinute,
      );
      if (!day.isAfter(current)) continue;
      final String target = JournalDateUtils.key(
        JournalDateUtils.addYears(day, -1),
      );
      final List<JournalEntry>? notes = entries[target];
      if (notes == null || notes.isEmpty) continue;
      final JournalEntry note = notes.first;
      final String text = note.text.trim();
      final String body = redact
          ? copy.onThisDayLockedBody
          : text.isNotEmpty
          ? (text.length > 70 ? '${text.substring(0, 67)}...' : text)
          : note.image != null
          ? copy.onThisDayPhotoBody
          : copy.onThisDayLockedBody;
      plan.add(<String, Object?>{
        'id': 1100 + i,
        'daily': false,
        'day': JournalDateUtils.key(day),
        'hour': schedule.pastHour,
        'minute': schedule.pastMinute,
        'targetDate': target,
        'entryId': note.id,
        'title': copy.onThisDayTitle,
        'body': body,
        'privateBody': copy.onThisDayLockedBody,
      });
    }
    return plan;
  }
}
