import 'dart:convert';

import 'package:file_picker/file_picker.dart';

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
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['json'],
      withData: true,
    );
    final PlatformFile? file = result?.files.singleOrNull;
    if (file == null) return null;
    final List<int>? bytes = file.bytes;
    if (bytes == null) return null;
    return BackupPickedFile(
      name: file.name,
      size: bytes.length,
      content: utf8.decode(bytes, allowMalformed: false),
    );
  }

  @override
  Future<String?> save(String fileName, String content) =>
      FilePicker.platform.saveFile(
        dialogTitle: fileName,
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: const <String>['json'],
        bytes: utf8.encode(content),
      );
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
