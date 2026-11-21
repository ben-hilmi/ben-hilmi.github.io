import 'package:memoria_flutter/data/datasources/local_database.dart';
import 'package:memoria_flutter/data/models/day_record.dart';

class InMemoryDayStore implements TransactionalDayStore {
  final Map<String, DayRecord> days = <String, DayRecord>{};
  final Map<String, String> meta = <String, String>{};

  @override
  Future<void> commitDays(
    Map<String, DayRecord> records,
    Map<String, String> metadata,
  ) async {
    days.addAll(records);
    meta.addAll(metadata);
  }

  @override
  Future<void> upsertDay(DayRecord record) async =>
      days[record.dateKey] = record;

  @override
  Future<Map<String, DayRecord>> readAllDays() async =>
      Map<String, DayRecord>.from(days);

  @override
  Future<void> deleteDay(String dateKey) async => days.remove(dateKey);

  @override
  Future<void> setMeta(String key, String value) async => meta[key] = value;

  @override
  Future<String?> getMeta(String key) async => meta[key];
}
