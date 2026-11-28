import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/day_record.dart';
import '../../core/crypto/aes_gcm.dart';
import 'database_platform.dart';

/// Gün kaydı yazma sözleşmesi (migrasyon testlerinde taklit edilir).
abstract interface class DayStore {
  Future<void> upsertDay(DayRecord record);
  Future<Map<String, DayRecord>> readAllDays();
  Future<void> deleteDay(String dateKey);
  Future<void> setMeta(String key, String value);
  Future<String?> getMeta(String key);
}

/// Production bulk writes commit days and recovery metadata together.
abstract interface class TransactionalDayStore implements DayStore {
  Future<void> commitDays(
    Map<String, DayRecord> records,
    Map<String, String> metadata,
  );
}

abstract interface class LargeJournalStore implements TransactionalDayStore {
  Stream<DayRecord> scanDays();
  Future<bool> hasDays({bool staged = false});
  Future<DayRecord?> readDay(String date, {bool staged = false});
  Future<SealedDay?> readPhoto(String id);
  Future<void> storePhotos(Map<String, SealedDay> photos);
  Future<void> deletePhotos(Set<String> ids);
  Future<bool> hasPhoto(String id);
  Stream<MapEntry<String, SealedDay>> scanPhotos();
  Future<void> clearStagedDays();
  Future<void> writeDayWithPhotos(
    DayRecord record,
    Map<String, SealedDay> photos, {
    bool staged = false,
  });
  Stream<DayRecord> scanStagedDays();
  Future<void> commitStagedDays(Map<String, String> metadata);
}

/// Yerel SQLite deposu. v120 IndexedDB `encrypted_days_v2` katmanının
/// Flutter karşılığıdır; şifreli gün kayıtlarını ve metadata tutar.
class LocalDatabase implements LargeJournalStore {
  LocalDatabase({this.fileName = 'memoria.db'});

  final String fileName;
  Database? _database;
  Future<Database>? _opening;

  Future<Database> open({String? directory}) {
    final Database? current = _database;
    if (current != null && current.isOpen) {
      return Future<Database>.value(current);
    }
    final Future<Database>? pending = _opening;
    if (pending != null) return pending;
    final Future<Database> opening = _open(directory: directory);
    _opening = opening;
    opening.then<void>(
      (_) {
        _opening = null;
      },
      onError: (Object _, StackTrace _) {
        _opening = null;
      },
    );
    return opening;
  }

  Future<Database> _open({String? directory}) async {
    // Masaüstünde native sqflite köprüsü yoktur; FFI factory'si tam zamanında
    // kurulur. Mobil/web yolu bu çağrıda değişmez.
    await initializeDatabasePlatform();
    final String dir = directory ?? await getDatabasesPath();
    final Database db = await openDatabase(
      p.join(dir, fileName),
      version: 2,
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
        await _createLargeJournalTables(database);
      },
      onUpgrade: (Database db, int oldVersion, int newVersion) async {
        if (oldVersion < 2) await _createLargeJournalTables(db);
      },
    );
    _database = db;
    return db;
  }

  static Future<void> _createLargeJournalTables(DatabaseExecutor db) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS photos (id TEXT PRIMARY KEY, version INTEGER NOT NULL, provider TEXT NOT NULL, iv TEXT NOT NULL, data TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE IF NOT EXISTS migration_days (dateKey TEXT PRIMARY KEY, version INTEGER NOT NULL, provider TEXT NOT NULL, iv TEXT NOT NULL, data TEXT NOT NULL, updatedAt TEXT NOT NULL)',
    );
  }

  @override
  Future<bool> hasDays({bool staged = false}) async {
    final Database db = await open();
    return (await db.query(
      staged ? 'migration_days' : 'days',
      columns: <String>['dateKey'],
      limit: 1,
    )).isNotEmpty;
  }

  @override
  Future<DayRecord?> readDay(String date, {bool staged = false}) async {
    final Map<String, Object?>? row = await _readSealed(
      staged ? 'migration_days' : 'days',
      'dateKey',
      date,
    );
    return row == null ? null : DayRecord.fromJson(date, row);
  }

  Stream<DayRecord> _scan(String table) async* {
    final Database db = await open();
    String? cursor;
    while (true) {
      // Bound a page to 768 KiB of payload. Long rows are read separately.
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT dateKey, version, provider, iv, '
        'CASE WHEN length(data) <= 12288 THEN data END AS data '
        'FROM $table ${cursor == null ? '' : 'WHERE dateKey > ?'} '
        'ORDER BY dateKey ASC LIMIT 64',
        cursor == null ? null : <Object?>[cursor],
      );
      if (rows.isEmpty) return;
      for (final Map<String, Object?> row in rows) {
        final String date = row['dateKey'] as String;
        cursor = date;
        final DayRecord? day = row['data'] == null
            ? await readDay(date, staged: table == 'migration_days')
            : DayRecord.fromJson(date, row);
        if (day != null) yield day;
      }
    }
  }

  Stream<String> _scanKeys(String table, String column) async* {
    final Database db = await open();
    String? after;
    while (true) {
      final List<Map<String, Object?>> rows = await db.query(
        table,
        columns: <String>[column],
        where: after == null ? null : '$column > ?',
        whereArgs: after == null ? null : <Object?>[after],
        orderBy: '$column ASC',
        limit: 128,
      );
      if (rows.isEmpty) return;
      for (final Map<String, Object?> row in rows) {
        final String key = row[column] as String;
        after = key;
        yield key;
      }
    }
  }

  Future<Map<String, Object?>?> _readSealed(
    String table,
    String column,
    String id,
  ) async {
    final Database db = await open();
    const int sliceSize = 256 * 1024;
    // CursorWindow has a fixed size on Android. Read oversized legacy rows
    // in slices so even one large record can be recovered.
    final List<Map<String, Object?>> head = await db.rawQuery(
      'SELECT version, provider, iv, length(data) AS size, substr(data, 1, ?) AS slice FROM $table WHERE $column = ?',
      <Object?>[sliceSize, id],
    );
    if (head.isEmpty) return null;
    final Map<String, Object?> header = head.single;
    final int size = header['size'] as int;
    final String first = header['slice'] as String;
    if (size <= sliceSize) return <String, Object?>{...header, 'data': first};
    final StringBuffer content = StringBuffer(first);
    for (int offset = sliceSize; offset < size; offset += sliceSize) {
      final List<Map<String, Object?>> rows = await db.rawQuery(
        'SELECT substr(data, ?, ?) AS slice FROM $table WHERE $column = ?',
        <Object?>[offset + 1, sliceSize, id],
      );
      if (rows.isEmpty) throw StateError('JOURNAL_ROW_CHANGED');
      content.write(rows.single['slice'] as String);
    }
    return <String, Object?>{...header, 'data': content.toString()};
  }

  @override
  Stream<DayRecord> scanDays() => _scan('days');
  @override
  Stream<DayRecord> scanStagedDays() => _scan('migration_days');

  @override
  Future<SealedDay?> readPhoto(String id) async {
    final Map<String, Object?>? row = await _readSealed('photos', 'id', id);
    return row == null
        ? null
        : SealedDay.fromJson(Map<String, dynamic>.from(row));
  }

  @override
  Future<bool> hasPhoto(String id) async {
    final Database db = await open();
    return (await db.query(
      'photos',
      columns: <String>['id'],
      where: 'id = ?',
      whereArgs: <Object?>[id],
      limit: 1,
    )).isNotEmpty;
  }

  @override
  Stream<MapEntry<String, SealedDay>> scanPhotos() async* {
    await for (final String id in _scanKeys('photos', 'id')) {
      final SealedDay? photo = await readPhoto(id);
      if (photo != null) yield MapEntry(id, photo);
    }
  }

  @override
  Future<void> clearStagedDays() async {
    final Database db = await open();
    await db.delete('migration_days');
  }

  @override
  Future<void> storePhotos(Map<String, SealedDay> photos) async {
    if (photos.isEmpty) return;
    final Database db = await open();
    await db.transaction((Transaction tx) async {
      for (final MapEntry<String, SealedDay> photo in photos.entries) {
        await tx.insert('photos', <String, Object?>{
          'id': photo.key,
          ...photo.value.toJson(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  @override
  Future<void> deletePhotos(Set<String> ids) async {
    if (ids.isEmpty) return;
    final Database db = await open();
    await db.transaction((Transaction tx) async {
      for (final String id in ids) {
        await tx.delete('photos', where: 'id = ?', whereArgs: <Object?>[id]);
      }
    });
  }

  @override
  Future<void> writeDayWithPhotos(
    DayRecord record,
    Map<String, SealedDay> photos, {
    bool staged = false,
  }) async {
    final Database db = await open();
    await db.transaction((Transaction tx) async {
      // Do not collect a second full-size batch of encoded photo payloads.
      for (final MapEntry<String, SealedDay> photo in photos.entries) {
        await tx.insert('photos', <String, Object?>{
          'id': photo.key,
          ...photo.value.toJson(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await tx.insert(staged ? 'migration_days' : 'days', <String, Object?>{
        'dateKey': record.dateKey,
        ...record.toJson(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  @override
  Future<void> commitStagedDays(Map<String, String> metadata) async {
    final Database db = await open();
    await db.transaction((Transaction tx) async {
      await tx.execute(
        'INSERT OR REPLACE INTO days '
        '(dateKey, version, provider, iv, data, updatedAt) '
        'SELECT dateKey, version, provider, iv, data, updatedAt '
        'FROM migration_days',
      );
      for (final MapEntry<String, String> item in metadata.entries) {
        await tx.insert('meta', <String, Object?>{
          'key': item.key,
          'value': item.value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await tx.delete('migration_days');
    });
  }

  @override
  Future<void> commitDays(
    Map<String, DayRecord> records,
    Map<String, String> metadata,
  ) async {
    final Database db = await open();
    await db.transaction((Transaction tx) async {
      final Batch batch = tx.batch();
      for (final DayRecord record in records.values) {
        batch.insert('days', <String, Object?>{
          'dateKey': record.dateKey,
          ...record.toJson(),
          'updatedAt': DateTime.now().toUtc().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final MapEntry<String, String> item in metadata.entries) {
        batch.insert('meta', <String, Object?>{
          'key': item.key,
          'value': item.value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<void> upsertDay(DayRecord record) async {
    final Database db = await open();
    await db.insert('days', <String, Object?>{
      'dateKey': record.dateKey,
      ...record.toJson(),
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<Map<String, DayRecord>> readAllDays() async {
    final Map<String, DayRecord> records = <String, DayRecord>{};
    await for (final DayRecord day in scanDays()) {
      records[day.dateKey] = day;
    }
    return records;
  }

  @override
  Future<void> deleteDay(String dateKey) async {
    final Database db = await open();
    await db.delete(
      'days',
      where: 'dateKey = ?',
      whereArgs: <Object?>[dateKey],
    );
  }

  @override
  Future<void> setMeta(String key, String value) async {
    final Database db = await open();
    await db.insert('meta', <String, Object?>{
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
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
    try {
      await _opening;
    } on Object {
      /* No database was opened. */
    }
    final Database? db = _database;
    _database = null;
    if (db != null && db.isOpen) await db.close();
  }
}
