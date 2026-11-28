import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:memoria_flutter/data/datasources/local_database.dart';
import 'package:memoria_flutter/data/models/day_record.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel sqfliteChannel = MethodChannel('com.tekartik.sqflite');
  final DatabaseFactory? previousFactory = databaseFactoryOrNull;
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late LocalDatabase db;
  late List<MethodCall> calls;
  late List<Map<String, Object?>> Function(String sql, List<Object?>? args)
  responder;

  List<String> sqls() => calls
      .where(
        (MethodCall call) =>
            call.method == 'execute' ||
            call.method == 'query' ||
            call.method == 'insert' ||
            call.method == 'update' ||
            call.method == 'batch',
      )
      .map((MethodCall call) {
        final Object? sql = (call.arguments as Map?)?['sql'];
        return sql is String ? sql : call.method;
      })
      .toList();

  setUp(() {
    calls = <MethodCall>[];
    responder = (String sql, List<Object?>? args) {
      if (sql.contains('user_version')) {
        return <Map<String, Object?>>[
          <String, Object?>{'user_version': 0},
        ];
      }
      if (sql.contains('FROM meta')) {
        return <Map<String, Object?>>[
          <String, Object?>{'value': 'stored'},
        ];
      }
      return <Map<String, Object?>>[];
    };

    messenger.setMockMethodCallHandler(sqfliteChannel, (MethodCall call) async {
      calls.add(call);
      final Map<String, Object?>? args = (call.arguments as Map?)
          ?.cast<String, Object?>();
      switch (call.method) {
        case 'getDatabasesPath':
          return 'C:/memoria-test';
        case 'openDatabase':
          return 1;
        case 'query':
          return responder(
            args?['sql'] as String? ?? '',
            args?['arguments'] as List<Object?>?,
          );
        case 'execute':
        case 'closeDatabase':
          return null;
        case 'insert':
        case 'update':
          return 1;
        case 'batch':
          return <Object?>[];
      }
      return null;
    });

    databaseFactory = databaseFactorySqflitePlugin;
    db = LocalDatabase();
  });

  tearDown(() async {
    await db.close();
    messenger.setMockMethodCallHandler(sqfliteChannel, null);
    databaseFactoryOrNull = previousFactory;
  });

  test(
    'open tek sefer açılır, tabloları kurar ve close sonrası yeniden açılır',
    () async {
      await db.open(directory: 'C:/memoria-test');
      await db.open(directory: 'C:/memoria-test');

      expect(
        calls.where((MethodCall call) => call.method == 'openDatabase'),
        hasLength(1),
      );
      for (final String table in <String>[
        'CREATE TABLE days',
        'CREATE TABLE meta',
        'CREATE TABLE IF NOT EXISTS photos',
        'CREATE TABLE IF NOT EXISTS migration_days',
      ]) {
        expect(
          sqls().any((String sql) => sql.startsWith(table)),
          isTrue,
          reason: '$table oluşturulmalı',
        );
      }

      await db.close();
      await db.open(directory: 'C:/memoria-test');
      expect(
        calls.where((MethodCall call) => call.method == 'openDatabase'),
        hasLength(2),
      );
    },
  );

  test(
    'staged gün sorgusu ve temizliği migration tablosunu hedefler',
    () async {
      expect(await db.hasDays(staged: true), isFalse);
      await db.clearStagedDays();

      expect(
        sqls().any((String sql) => sql.contains('FROM migration_days')),
        isTrue,
      );
      expect(sqls(), contains('DELETE FROM migration_days'));
    },
  );

  test(
    'staged commit tek transaction içinde günleri ve metayı taşır',
    () async {
      await db.commitStagedDays(<String, String>{'migrated': 'true'});

      expect(
        sqls(),
        contains(
          'INSERT OR REPLACE INTO days '
          '(dateKey, version, provider, iv, data, updatedAt) '
          'SELECT dateKey, version, provider, iv, data, updatedAt '
          'FROM migration_days',
        ),
      );
      expect(sqls(), contains('DELETE FROM migration_days'));
      expect(
        calls
            .where((MethodCall call) => call.method == 'insert')
            .map(
              (MethodCall call) =>
                  (call.arguments as Map?)?['values'] ??
                  (call.arguments as Map?)?['arguments'],
            ),
        isNotEmpty,
      );
    },
  );

  test('toplu commit batch ve noResult bayrağıyla gönderilir', () async {
    await db.commitDays(<String, DayRecord>{}, <String, String>{'k': 'v'});

    final Map<String, Object?>? batchArgs =
        (calls
                    .where((MethodCall call) => call.method == 'batch')
                    .single
                    .arguments
                as Map?)
            ?.cast<String, Object?>();
    expect(batchArgs?['noResult'], isTrue);
  });

  test('metadata yazma ve okuma aynı anahtarı kullanır', () async {
    await db.setMeta('k', 'yazilan');

    expect(await db.getMeta('k'), 'stored');
    expect(
      calls.where((MethodCall call) => call.method == 'insert'),
      isNotEmpty,
    );

    responder = (String sql, List<Object?>? args) => <Map<String, Object?>>[];
    expect(await db.getMeta('missing'), isNull);
  });

  test('büyük şifreli satırlar 256 KiB dilimlerde okunur', () async {
    const int slice = 256 * 1024;
    final String first = 'x' * slice;
    responder = (String sql, List<Object?>? args) {
      if (sql.contains('AS size')) {
        return <Map<String, Object?>>[
          <String, Object?>{
            'version': 2,
            'provider': 'aes-gcm',
            'iv': 'iv',
            'size': slice + 2,
            'slice': first,
          },
        ];
      }
      if (sql.contains('substr(data, ?, ?)')) {
        expect(args, <Object?>[slice + 1, slice, '2026-11-24']);
        return <Map<String, Object?>>[
          <String, Object?>{'slice': 'yz'},
        ];
      }
      return <Map<String, Object?>>[];
    };

    final DayRecord? day = await db.readDay('2026-11-24');

    expect(day, isNotNull);
    expect(day!.version, 2);
    expect(day.provider, 'aes-gcm');
    expect(day.data, '${first}yz');
  });

  test(
    'satır dilimleri okunamazsa JOURNAL_ROW_CHANGED hatası verilir',
    () async {
      responder = (String sql, List<Object?>? args) {
        if (sql.contains('AS size')) {
          return <Map<String, Object?>>[
            <String, Object?>{
              'version': 2,
              'provider': 'aes-gcm',
              'iv': 'iv',
              'size': (256 * 1024) + 2,
              'slice': 'x' * (256 * 1024),
            },
          ];
        }
        return <Map<String, Object?>>[];
      };

      await expectLater(
        db.readDay('2026-11-24'),
        throwsA(
          isA<StateError>().having(
            (StateError error) => error.message,
            'message',
            contains('JOURNAL_ROW_CHANGED'),
          ),
        ),
      );
    },
  );
}
