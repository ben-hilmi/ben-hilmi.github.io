// Koşullu veritabanı kurulumu: `dart.library.io` varsa FFI, yoksa no-op.
export 'database_platform_stub.dart'
    if (dart.library.io) 'database_platform_io.dart';
