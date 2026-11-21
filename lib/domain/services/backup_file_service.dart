import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../core/constants/crypto_constants.dart';
import '../../core/crypto/backup_codec.dart';

/// Yedek dosyası seçme/kaydetme sözleşmesi.
///
/// Soyutlanarak widget testlerinde sahte dosya sistemi kullanılabilir; gerçek
/// uygulamada [PlatformBackupFileService] Android cihaz dosyalarını kullanır.
abstract interface class BackupFileService {
  Future<BackupPickedFile?> pick();

  /// Vite `exportEntries(..., {saveAs:true})` karşılığı. Kullanıcı kaydetme
  /// penceresini iptal ederse `null` döner ve yedek "hazır" sayılmaz.
  Future<String?> save(String fileName, String content);
}

class BackupPickedFile {
  const BackupPickedFile({
    required this.name,
    required this.size,
    required this.content,
  });

  final String name;
  final int size;
  final String content;
}

class PlatformBackupFileService implements BackupFileService {
  @override
  Future<BackupPickedFile?> pick() async {
    final PlatformFile? file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const <String>['json'],
    );
    if (file == null) return null;
    final int? reportedSize = file.lengthSync();
    if (reportedSize != null && reportedSize > CryptoConstants.maxBackupBytes) {
      throw const BackupTooLargeException();
    }
    final BytesBuilder buffer = BytesBuilder(copy: false);
    await for (final Uint8List chunk in file.readAsByteStream()) {
      if (buffer.length + chunk.length > CryptoConstants.maxBackupBytes) {
        throw const BackupTooLargeException();
      }
      buffer.add(chunk);
    }
    final Uint8List bytes = buffer.takeBytes();
    return BackupPickedFile(
      name: file.name,
      size: bytes.length,
      content: utf8.decode(bytes, allowMalformed: false),
    );
  }

  @override
  Future<String?> save(String fileName, String content) async {
    final Uri? saved = await FilePicker.saveFile(
      dialogTitle: fileName,
      fileName: fileName,
      bytes: utf8.encode(content),
    );
    return saved?.toString();
  }
}

class InMemoryBackupFileService implements BackupFileService {
  InMemoryBackupFileService({this.picked, this.savedPath = '/tmp/backup.json'});

  final BackupPickedFile? picked;
  final String? savedPath;

  final List<String> savedNames = <String>[];
  final List<String> savedContents = <String>[];

  @override
  Future<BackupPickedFile?> pick() async => picked;

  @override
  Future<String?> save(String fileName, String content) async {
    savedNames.add(fileName);
    savedContents.add(content);
    return savedPath;
  }
}
