import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import '../../core/constants/crypto_constants.dart';
import '../../core/crypto/aes_gcm.dart';
import '../../core/crypto/backup_codec.dart';
import '../models/journal_entry.dart';
import 'local_database.dart';

class PreparedPhotoDay {
  const PreparedPhotoDay(this.entries, this.photos);
  final List<JournalEntry> entries;
  final Map<String, SealedDay> photos;
}

/// References are internal only. Portable backups always contain data URLs.
abstract final class JournalPhotos {
  static const String prefix = 'memoria-photo:';
  static final RegExp _reference = RegExp(r'^memoria-photo:[a-f0-9]{64}$');
  static bool isReference(String data) => _reference.hasMatch(data);
  static String photoId(String data) {
    if (!isReference(data)) {
      throw const InvalidBackupException('INVALID_PHOTO_REFERENCE');
    }
    return data.substring(prefix.length);
  }

  static String aad(String id) => 'memoria-photo:v1:$id';

  static Future<PreparedPhotoDay> prepare(
    List<JournalEntry> entries,
    LargeJournalStore store,
    List<int> key,
  ) async {
    final List<JournalEntry> prepared = <JournalEntry>[];
    final Map<String, SealedDay> photos = <String, SealedDay>{};
    for (final JournalEntry entry in entries) {
      final String? image = entry.image;
      if (image == null) {
        prepared.add(entry);
        continue;
      }
      if (isReference(image)) {
        if (!photos.containsKey(photoId(image)) &&
            !await store.hasPhoto(photoId(image))) {
          throw const BackupException('PHOTO_MISSING');
        }
        prepared.add(entry);
        continue;
      }
      if (!image.startsWith('data:image/')) {
        throw const InvalidBackupException('INVALID_PHOTO');
      }
      // The identifier is stable within this journal and cannot be used to
      // match known photos against an extracted SQLite file without its key.
      final String id = (await Hmac.sha256().calculateMac(
        utf8.encode(image),
        secretKey: SecretKey(key),
      )).bytes.map((int b) => b.toRadixString(16).padLeft(2, '0')).join();
      if (!photos.containsKey(id)) {
        final DayCipher cipher = DayCipher();
        final SealedDay? saved = await store.readPhoto(id);
        bool intact = false;
        if (saved != null) {
          try {
            intact =
                await cipher.open(dateKey: aad(id), sealed: saved, key: key) ==
                image;
          } on SecretBoxAuthenticationError {
            // The inline source is available and can repair this identical photo.
          } on FormatException {
            // The inline source is available and can repair this identical photo.
          } on Object {
            // A malformed stored nonce raises ArgumentError (an Error), which
            // must not abort the whole day load. The inline data URL is intact
            // and the photo is rewritten below.
          }
        }
        if (!intact) {
          photos[id] = await cipher.seal(
            dateKey: aad(id),
            plainText: image,
            key: key,
            provider: CryptoConstants.androidProvider,
          );
        }
      }
      prepared.add(entry.copyWith(image: '$prefix$id'));
      await Future<void>.delayed(Duration.zero);
    }
    return PreparedPhotoDay(prepared, photos);
  }

  static List<JournalEntry> decodeDay(String date, String plain) {
    // Validate the same v120 fields while keeping private references outside
    // the portable backup validator. Never admit a reference from an import.
    final Object? parsed = jsonDecode(plain);
    if (parsed is! List) throw const InvalidBackupException('INVALID_DAY');
    final Map<int, String> references = <int, String>{};
    for (int i = 0; i < parsed.length; i++) {
      final dynamic row = parsed[i];
      if (row is Map &&
          row['image'] is String &&
          isReference(row['image'] as String)) {
        references[i] = row.remove('image') as String;
      }
    }
    final List<JournalEntry> entries = BackupCodec.validateDayEntries(
      date,
      parsed,
    );
    return <JournalEntry>[
      for (int i = 0; i < entries.length; i++)
        references[i] == null
            ? entries[i]
            : entries[i].copyWith(image: references[i]),
    ];
  }
}
