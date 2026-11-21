import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../constants/crypto_constants.dart';
import '../../data/models/backup_model.dart';
import '../../data/models/journal_entry.dart';

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => 'BackupException: $message';
}

class BackupTooLargeException extends BackupException {
  const BackupTooLargeException() : super('BACKUP_TOO_LARGE');
}

class InvalidBackupException extends BackupException {
  const InvalidBackupException(super.message);
}

/// Birleştirme özeti — v120 `mergeBackup` / `mergeFullBackup` karşılığı.
class MergeResult {
  const MergeResult({
    required this.entries,
    required this.count,
    required this.duplicates,
    required this.conflicts,
    this.drafts = const <String, DraftModel>{},
    this.trash = const <TrashItem>[],
    this.draftConflicts = 0,
  });

  final JournalEntries entries;
  final int count;
  final int duplicates;
  final int conflicts;
  final Map<String, DraftModel> drafts;
  final List<TrashItem> trash;
  final int draftConflicts;
}

/// v120 yedek biçimlerini okur/yazar (düz JSON, şifresiz).
///
/// Desteklenenler:
///  - `memoria-full` v1  → entries + drafts + trash
///  - `memoria` v2       → yalnızca entries
///  - düz `dateKey → entry[]` haritası (en eski biçim)
class BackupCodec {
  static const Uuid _uuid = Uuid();
  static const int maxBytes = CryptoConstants.maxBackupBytes;

  static final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
  static final RegExp _imagePattern = RegExp(
    r'^data:image/(jpeg|png|webp|gif);base64,[A-Za-z0-9+/=\s]+$',
  );
  static const Set<String> _allowedColors = <String>{
    'yellow',
    'red',
    'blue',
    'green',
    'purple',
  };

  /// Exact UTF-8 byte count without allocating a second copy of the journal.
  static int utf8Size(String value) {
    int bytes = 0;
    for (int i = 0; i < value.length; i++) {
      final int unit = value.codeUnitAt(i);
      if (unit < 0x80) {
        bytes++;
      } else if (unit < 0x800) {
        bytes += 2;
      } else if (unit >= 0xD800 &&
          unit <= 0xDBFF &&
          i + 1 < value.length &&
          value.codeUnitAt(i + 1) >= 0xDC00 &&
          value.codeUnitAt(i + 1) <= 0xDFFF) {
        bytes += 4;
        i++;
      } else {
        bytes += 3;
      }
    }
    return bytes;
  }

  // ---------------------------------------------------------------- encode

  static String encode(
    JournalEntries entries, {
    Map<String, DraftModel> drafts = const <String, DraftModel>{},
    List<TrashItem> trash = const <TrashItem>[],
    String? exportedAt,
    int? sizeLimit,
  }) {
    final BackupModel model = BackupModel(
      format: 'memoria-full',
      version: 1,
      entries: entries,
      drafts: drafts,
      trash: trash,
      exportedAt: exportedAt,
    );
    final String content = jsonEncode(model.toJson());
    if (utf8Size(content) > (sizeLimit ?? maxBytes)) {
      throw const BackupTooLargeException();
    }
    return content;
  }

  // ---------------------------------------------------------------- decode

  static BackupModel decode(String content, {int? sizeLimit}) {
    if (utf8Size(content) > (sizeLimit ?? maxBytes)) {
      throw const BackupTooLargeException();
    }
    final Object? parsed;
    try {
      parsed = jsonDecode(content);
    } on FormatException {
      throw const InvalidBackupException('Invalid JSON.');
    }
    return validateBackup(parsed);
  }

  static BackupModel validateBackup(Object? value) {
    if (value is Map && value['format'] == 'memoria-full') {
      if (value['version'] != 1) {
        throw const InvalidBackupException('Unsupported backup version.');
      }
      final JournalEntries entries = _validateEntries(value['entries']);
      final Object? rawDrafts = value['drafts'];
      final Object? rawTrash = value['trash'];
      if (rawDrafts is! Map || rawTrash is! List) {
        throw const InvalidBackupException('Invalid backup.');
      }

      final Map<String, DraftModel> drafts = <String, DraftModel>{};
      rawDrafts.forEach((Object? key, Object? draft) {
        final String date = key.toString();
        if (!validDateKey(date) || draft is! Map || draft['text'] is! String) {
          throw const InvalidBackupException('Invalid draft.');
        }
        final Map<String, dynamic> map = draft.cast<String, dynamic>();
        _validateEntries(<String, dynamic>{
          date: <dynamic>[
            <String, dynamic>{
              'id': 'draft',
              'time': '00:00',
              'text': map['text'],
              if (map['image'] != null) 'image': map['image'],
            },
          ],
        });
        if (map['editingEntry'] != null) {
          _validateEntries(<String, dynamic>{
            date: <dynamic>[map['editingEntry']],
          });
        }
        drafts[date] = DraftModel.fromJson(map, fallbackId: 'draft');
      });

      final List<TrashItem> trash = <TrashItem>[];
      for (final Object? item in rawTrash) {
        if (item is! Map || item['trashId'] is! String) {
          throw const InvalidBackupException('Invalid trash.');
        }
        final Map<String, dynamic> map = item.cast<String, dynamic>();
        final String dateKey = (map['dateKey'] as String?) ?? '';
        _validateEntries(<String, dynamic>{
          dateKey: <dynamic>[map['entry']],
        });
        trash.add(TrashItem.fromJson(map));
      }

      return BackupModel(
        format: 'memoria-full',
        version: 1,
        entries: entries,
        drafts: drafts,
        trash: trash,
        exportedAt: value['exportedAt'] as String?,
      );
    }

    if (value is Map && value['format'] == 'memoria') {
      if (value['version'] != 2) {
        throw const InvalidBackupException('Unsupported backup version.');
      }
      return BackupModel(
        format: 'memoria',
        version: 2,
        entries: _validateEntries(value['entries']),
        exportedAt: value['exportedAt'] as String?,
      );
    }

    return BackupModel(
      format: 'memoria',
      version: 2,
      entries: _validateEntries(value),
    );
  }

  /// Migrasyon sırasında yalnızca günleri çözmek için kullanılır.
  static JournalEntries decodeEntriesOnly(String content) =>
      _validateEntries(jsonDecode(content));

  /// Şifresi çözülmüş tek bir günün JSON listesini doğrular.
  static List<JournalEntry> decodeDayEntries(String dateKey, String content) =>
      validateDayEntries(dateKey, jsonDecode(content));

  static List<JournalEntry> validateDayEntries(String dateKey, Object? value) {
    if (!validDateKey(dateKey)) {
      throw InvalidBackupException('Invalid date: $dateKey');
    }
    final JournalEntries parsed = _validateEntries(<String, dynamic>{
      dateKey: value,
    });
    return parsed[dateKey] ?? <JournalEntry>[];
  }

  // -------------------------------------------------------------- validation

  static bool validDateKey(String key) {
    if (!_datePattern.hasMatch(key)) return false;
    final List<int> parts = key.split('-').map(int.parse).toList();
    final DateTime date = DateTime.utc(parts[0], parts[1], parts[2]);
    return date.year == parts[0] &&
        date.month == parts[1] &&
        date.day == parts[2];
  }

  static JournalEntries _validateEntries(Object? data) {
    if (data is! Map) {
      throw const InvalidBackupException('Invalid backup structure.');
    }
    final JournalEntries result = <String, List<JournalEntry>>{};
    data.forEach((Object? key, Object? list) {
      final String date = key.toString();
      if (!validDateKey(date) || list is! List) {
        throw InvalidBackupException('Invalid date or entry list: $date');
      }
      result[date] = list
          .map((Object? item) => _validateEntry(item))
          .toList(growable: true);
    });
    return result;
  }

  static JournalEntry _validateEntry(Object? item) {
    if (item is! Map) {
      throw const InvalidBackupException('Invalid note.');
    }
    final Map<String, dynamic> map = item.cast<String, dynamic>();

    if (map['text'] is! String) {
      throw const InvalidBackupException('Invalid note: text.');
    }
    final Object? image = map['image'];
    if (image != null && (image is! String || !_imagePattern.hasMatch(image))) {
      throw const InvalidBackupException('Invalid photo.');
    }
    final Object? time = map['time'];
    if (time is! String || !_timePattern.hasMatch(time)) {
      throw const InvalidBackupException('Invalid time.');
    }
    final Object? id = map['id'];
    if (id != null && id is! String && id is! num) {
      throw const InvalidBackupException('Invalid note identity.');
    }
    if (map['mood'] != null && map['mood'] is! String) {
      throw const InvalidBackupException('Invalid mood.');
    }
    if (map['color'] != null && !_allowedColors.contains(map['color'])) {
      throw const InvalidBackupException('Invalid color.');
    }
    if (map['favorite'] != null && map['favorite'] is! bool) {
      throw const InvalidBackupException('Invalid favorite.');
    }
    final Object? tags = map['tags'];
    if (tags != null &&
        (tags is! List ||
            tags.length > 20 ||
            tags.any((Object? tag) => tag is! String || tag.length > 40))) {
      throw const InvalidBackupException('Invalid tags.');
    }

    return JournalEntry.fromJson(map, fallbackId: _uuid.v4());
  }

  // ------------------------------------------------------------------ merge

  static MergeResult mergeBackup(
    JournalEntries current,
    JournalEntries incoming, {
    Map<String, DraftModel> drafts = const <String, DraftModel>{},
    List<TrashItem> trash = const <TrashItem>[],
  }) {
    final JournalEntries entries = <String, List<JournalEntry>>{
      for (final MapEntry<String, List<JournalEntry>> entry in current.entries)
        entry.key: <JournalEntry>[...entry.value],
    };
    var count = 0;
    var duplicates = 0;
    var conflicts = 0;

    incoming.forEach((String date, List<JournalEntry> list) {
      final List<JournalEntry> merged = <JournalEntry>[...?entries[date]];
      for (final JournalEntry item in list) {
        JournalEntry? sameId;
        for (final JournalEntry candidate in merged) {
          if (candidate.id == item.id) {
            sameId = candidate;
            break;
          }
        }
        final bool sameContent =
            (sameId != null && sameId.sameContent(item)) ||
            merged.any((JournalEntry candidate) => candidate.sameContent(item));
        if (sameId != null && sameContent) {
          duplicates++;
          continue;
        }
        final JournalEntry entry = sameId != null
            ? item.copyWith(id: _uuid.v4())
            : item;
        if (sameId != null) conflicts++;
        merged.add(entry);
        count++;
      }
      if (merged.isNotEmpty) {
        merged.sort(
          (JournalEntry a, JournalEntry b) => a.time.compareTo(b.time),
        );
        entries[date] = merged;
      }
    });

    return MergeResult(
      entries: entries,
      count: count,
      duplicates: duplicates,
      conflicts: conflicts,
      drafts: drafts,
      trash: trash,
    );
  }

  static MergeResult mergeFull(
    JournalEntries current,
    Map<String, DraftModel> currentDrafts,
    List<TrashItem> currentTrash,
    BackupModel incoming,
  ) {
    final MergeResult merged = mergeBackup(
      current,
      incoming.entries,
      drafts: currentDrafts,
      trash: currentTrash,
    );
    final Map<String, DraftModel> drafts = <String, DraftModel>{
      ...merged.drafts,
    };
    final List<TrashItem> trash = <TrashItem>[...merged.trash];
    var draftConflicts = 0;

    incoming.drafts.forEach((String date, DraftModel draft) {
      final DraftModel? active = drafts[date];
      if (active == null) {
        drafts[date] = draft;
      } else if (!_sameDraft(active, draft)) {
        final JournalEntry recovered = JournalEntry(
          id: 'restored-draft',
          time: '00:00',
          text: draft.text,
          image: draft.image,
        );
        final bool alreadyThere = trash.any(
          (TrashItem item) =>
              item.dateKey == date &&
              item.entry.id == 'restored-draft' &&
              _sameDraft(
                DraftModel(text: item.entry.text, image: item.entry.image),
                DraftModel(text: draft.text, image: draft.image),
              ),
        );
        if (!alreadyThere) {
          trash.add(
            TrashItem(
              trashId: _uuid.v4(),
              dateKey: date,
              entry: recovered,
              deletedAt: DateTime.now().toUtc().toIso8601String(),
            ),
          );
        }
        draftConflicts++;
      }
    });

    for (final TrashItem item in incoming.trash) {
      final int sameIndex = trash.indexWhere(
        (TrashItem old) => old.trashId == item.trashId,
      );
      if (sameIndex == -1) {
        trash.add(item);
      } else if (trash[sameIndex].dateKey != item.dateKey ||
          trash[sameIndex].entry.toJson().toString() !=
              item.entry.toJson().toString()) {
        final bool exists = trash.any(
          (TrashItem old) =>
              old.dateKey == item.dateKey &&
              old.entry.toJson().toString() == item.entry.toJson().toString(),
        );
        if (!exists) {
          trash.add(
            TrashItem(
              trashId: _uuid.v4(),
              dateKey: item.dateKey,
              entry: item.entry,
              deletedAt: item.deletedAt,
            ),
          );
        }
      }
    }

    return MergeResult(
      entries: merged.entries,
      count: merged.count,
      duplicates: merged.duplicates,
      conflicts: merged.conflicts,
      drafts: drafts,
      trash: trash,
      draftConflicts: draftConflicts,
    );
  }

  static bool _sameDraft(DraftModel a, DraftModel b) {
    return a.text == b.text &&
        a.image == b.image &&
        a.editingEntry?.toJson().toString() ==
            b.editingEntry?.toJson().toString();
  }
}
