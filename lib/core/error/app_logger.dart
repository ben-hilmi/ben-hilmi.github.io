import 'package:flutter/foundation.dart' show kDebugMode;

/// Debug derlemelerinde çalışan minimal hata günlükçüsü.
///
/// GÜVENLİK: `error.toString()` asla yazılmaz; yalnızca hata tipi ve yığın
/// izi loglanır. Böylece şifre çözme/yükleme hatalarında not metni sızdırılmaz.
abstract final class AppLogger {
  static void warn(String tag, Object error, [StackTrace? stack]) {
    if (!kDebugMode) return;
    // ignore: avoid_print
    print('[memoria:$tag] ${error.runtimeType}');
    if (stack != null) {
      // ignore: avoid_print
      print(stack);
    }
  }
}
