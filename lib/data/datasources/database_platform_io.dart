import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

/// Masaüstünde `sqflite` native köprüsü bulunmadığından FFI factory'sine geçilir.
///
/// Android/iOS yoluna dokunulmaz: orada orijinal `sqflite` köprüsü kullanılır.
/// Birden fazla `LocalDatabase.open()` çağrısı aynı factory'yi tekrar atar; bu
/// idempotenttir ve açık veritabanlarını etkilemez.
Future<void> initializeDatabasePlatform() async {
  final bool desktop =
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS;
  if (!desktop) return;
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}
