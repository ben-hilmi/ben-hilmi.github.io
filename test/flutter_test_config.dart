import 'dart:async';

import 'package:memoria_flutter/presentation/widgets/memoria_blobs.dart';

/// Tüm testlerden önce çalışır (Flutter test altyapısı bu dosyayı otomatik
/// bulur). `MemoriaBlobs` sonsuz animasyonları `pumpAndSettle`'ı
/// kilitleyebildiği için test ortamında kapatılır.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  MemoriaBlobs.animationsEnabled = false;
  await testMain();
}
