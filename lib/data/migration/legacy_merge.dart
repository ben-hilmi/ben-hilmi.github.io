import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../models/journal_entry.dart';

/// Stable conflict IDs make interrupted migration retries idempotent.
Future<JournalEntries> mergeLegacyEntries(
  JournalEntries current,
  JournalEntries incoming,
) async {
  final JournalEntries result = <String, List<JournalEntry>>{
    for (final MapEntry<String, List<JournalEntry>> item in current.entries)
      item.key: List<JournalEntry>.from(item.value),
  };
  for (final MapEntry<String, List<JournalEntry>> day in incoming.entries) {
    final List<JournalEntry> list = result.putIfAbsent(
      day.key,
      () => <JournalEntry>[],
    );
    for (final JournalEntry entry in day.value) {
      if (list.any(
        (JournalEntry old) => old.id == entry.id && old.sameContent(entry),
      )) {
        continue;
      }
      JournalEntry next = entry;
      if (list.any((JournalEntry old) => old.id == entry.id)) {
        final Map<String, dynamic> content = entry.toJson()..remove('id');
        final Hash digest = await Sha256().hash(
          utf8.encode(
            '${day.key}\u0000${entry.id}\u0000${jsonEncode(content)}',
          ),
        );
        final String baseId =
            'legacy-${base64Url.encode(digest.bytes).replaceAll('=', '')}';
        next = entry.copyWith(id: baseId);
        int suffix = 0;
        while (list.any(
          (JournalEntry old) => old.id == next.id && !old.sameContent(next),
        )) {
          next = entry.copyWith(id: '$baseId-${++suffix}');
        }
        if (list.any(
          (JournalEntry old) => old.id == next.id && old.sameContent(next),
        )) {
          continue;
        }
      }
      list.add(next);
    }
    list.sort((JournalEntry a, JournalEntry b) => a.time.compareTo(b.time));
  }
  return result;
}
