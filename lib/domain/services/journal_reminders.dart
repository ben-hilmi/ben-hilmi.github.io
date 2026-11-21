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
  final StreamController<ReminderNavigation> _opened =
      StreamController<ReminderNavigation>.broadcast();
  ReminderNavigation? _pending;
  Future<void> _queue = Future<void>.value();
  int _privacyGeneration = 0;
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
    if (!supported || _permissionAttempted) return false;
    try {
      final Map<String, dynamic>? current = await channel
          .invokeMapMethod<String, dynamic>('notifications.permission');
      if (current?['granted'] == true) return false;
      _permissionAttempted = true;
      final Map<String, dynamic>? response = await channel
          .invokeMapMethod<String, dynamic>('notifications.requestPermission');
      return response?['prompted'] == true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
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

  Future<void> configure(JournalEntries entries, String language, bool redact) {
    if (!supported) return Future<void>.value();
    final List<Map<String, Object?>> plan = buildPlan(
      entries,
      language,
      redact,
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
  }) {
    final DateTime current = now ?? DateTime.now();
    final V120Copy copy = V120Copy(language);
    final List<Map<String, Object?>> plan = <Map<String, Object?>>[
      <String, Object?>{
        'id': 1001,
        'daily': true,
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
        11,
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
