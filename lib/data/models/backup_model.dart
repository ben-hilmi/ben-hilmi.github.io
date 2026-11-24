import 'journal_entry.dart';

/// v120 taslak yapısı: `dateKey -> {text, image, editingEntry?}`.
class DraftModel {
  final String text;
  final String? image;
  final JournalEntry? editingEntry;
  final String? entryId;

  const DraftModel({
    required this.text,
    this.image,
    this.editingEntry,
    this.entryId,
  });

  factory DraftModel.fromJson(
    Map<String, dynamic> json, {
    required String fallbackId,
  }) {
    final Object? editing = json['editingEntry'];
    return DraftModel(
      text: (json['text'] as String?) ?? '',
      image: json['image'] as String?,
      entryId: switch (json['entryId']) {
        final String id => id,
        _ => null,
      },
      editingEntry: editing is Map
          ? JournalEntry.fromJson(
              editing.cast<String, dynamic>(),
              fallbackId: fallbackId,
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'text': text,
    if (image != null) 'image': image,
    if (entryId != null) 'entryId': entryId,
    if (editingEntry != null) 'editingEntry': editingEntry!.toJson(),
  };
}

/// Çöp kutusu öğesi (v120 `extras.trash`).
class TrashItem {
  final String trashId;
  final String dateKey;
  final JournalEntry entry;
  final String deletedAt;

  const TrashItem({
    required this.trashId,
    required this.dateKey,
    required this.entry,
    required this.deletedAt,
  });

  factory TrashItem.fromJson(Map<String, dynamic> json) {
    final Object? rawEntry = json['entry'];
    final String id = (json['trashId'] as String?) ?? '';
    return TrashItem(
      trashId: id,
      dateKey: (json['dateKey'] as String?) ?? '',
      entry: rawEntry is Map
          ? JournalEntry.fromJson(
              rawEntry.cast<String, dynamic>(),
              fallbackId: id,
            )
          : JournalEntry.fromJson(<String, dynamic>{}, fallbackId: id),
      deletedAt: (json['deletedAt'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'trashId': trashId,
    'dateKey': dateKey,
    'entry': entry.toJson(),
    'deletedAt': deletedAt,
  };
}

/// Düz JSON yedek. Şifreli DEĞİLDİR (v120 gerçeği).
class BackupModel {
  final String format;
  final int version;
  final JournalEntries entries;
  final Map<String, DraftModel> drafts;
  final List<TrashItem> trash;
  final String? exportedAt;

  const BackupModel({
    required this.format,
    required this.version,
    required this.entries,
    this.drafts = const <String, DraftModel>{},
    this.trash = const <TrashItem>[],
    this.exportedAt,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
    'format': format,
    'version': version,
    if (exportedAt != null) 'exportedAt': exportedAt,
    'entries': entries.map(
      (String date, List<JournalEntry> list) => MapEntry<String, dynamic>(
        date,
        list.map((JournalEntry e) => e.toJson()).toList(),
      ),
    ),
    'drafts': drafts.map(
      (String date, DraftModel draft) =>
          MapEntry<String, dynamic>(date, draft.toJson()),
    ),
    'trash': trash.map((TrashItem item) => item.toJson()).toList(),
  };
}
