import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/day_record.dart';

/// Gün kaydı yazma sözleşmesi (migrasyon testlerinde taklit edilir).
abstract interface class DayStore {
  Future<void> upsertDay(DayRecord record);
  Future<Map<String, DayRecord>> readAllDays();
  Future<void> deleteDay(String dateKey);
  Future<void> setMeta(String key, String value);
  Future<String?> getMeta(String key);
}

/// Yerel SQLite deposu. v120 IndexedDB `encrypted_days_v2` katmanının
/// Flutter karşılığıdır; şifreli gün kayıtlarını ve metadata tutar.
class LocalDatabase implements DayStore {
  LocalDatabase({this.fileName = 'memoria.db'});

  final String fileName;
  Database? _database;

  Future<Database> open({String? directory}) async {
    final Database? current = _database;
    if (current != null && current.isOpen) return current;

    final String dir = directory ?? await getDatabasesPath();
    final Database db = await openDatabase(
      p.join(dir, fileName),
      version: 1,
      onCreate: (Database database, int version) async {
        await database.execute(
          'CREATE TABLE days ('
          'dateKey TEXT PRIMARY KEY, '
          'version INTEGER NOT NULL, '
          'provider TEXT NOT NULL, '
          'iv TEXT NOT NULL, '
          'data TEXT NOT NULL, '
          'updatedAt TEXT NOT NULL)',
        );
        await database.execute(
          'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
        );
      },
    );
    _database = db;
    return db;
  }

  @override
  Future<void> upsertDay(DayRecord record) async {
    final Database db = await open();
    await db.insert(
      'days',
      <String, Object?>{
        'dateKey': record.dateKey,
        ...record.toJson(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<Map<String, DayRecord>> readAllDays() async {
    final Database db = await open();
    final List<Map<String, Object?>> rows = await db.query('days');
    return <String, DayRecord>{
      for (final Map<String, Object?> row in rows)
        row['dateKey'] as String: DayRecord.fromJson(
          row['dateKey'] as String,
          row,
        ),
    };
  }

  @override
  Future<void> deleteDay(String dateKey) async {
    final Database db = await open();
    await db
        .delete('days', where: 'dateKey = ?', whereArgs: <Object?>[dateKey]);
  }

  @override
  Future<void> setMeta(String key, String value) async {
    final Database db = await open();
    await db.insert(
      'meta',
      <String, Object?>{'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<String?> getMeta(String key) async {
    final Database db = await open();
    final List<Map<String, Object?>> rows = await db.query(
      'meta',
      where: 'key = ?',
      whereArgs: <Object?>[key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> close() async {
    final Database? db = _database;
    _database = null;
    if (db != null && db.isOpen) await db.close();
  }
}
