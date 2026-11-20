/// v120 veri modeli: `dateKey -> List<JournalEntry>`.
///
/// Dikkat: `dateKey`, `createdAt`, `updatedAt`, `photoUri` alanları v120'de
/// yoktur (PRD v2'deki yanlış model kaldırıldı). `id` hem string hem sayı
/// olabilir; her zaman metne çevrilir.
class JournalEntry {
  final String id;
  final String time;
  final String text;
  final String? image;
  final String? mood;
  final String? color;
  final bool? favorite;
  final List<String>? tags;

  const JournalEntry({
    required this.id,
    required this.time,
    required this.text,
    this.image,
    this.mood,
    this.color,
    this.favorite,
    this.tags,
  });

  factory JournalEntry.fromJson(
    Map<String, dynamic> json, {
    required String fallbackId,
  }) {
    final Object? rawId = json['id'];
    final Object? rawTags = json['tags'];
    return JournalEntry(
      id: rawId == null ? fallbackId : rawId.toString(),
      time: (json['time'] as String?) ?? '',
      text: (json['text'] as String?) ?? '',
      image: json['image'] as String?,
      mood: json['mood'] as String?,
      color: json['color'] as String?,
      favorite: json['favorite'] as bool?,
      tags: rawTags is List
          ? rawTags.map((Object? tag) => tag.toString()).toList()
          : null,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'time': time,
        'text': text,
        if (image != null) 'image': image,
        if (mood != null) 'mood': mood,
        if (color != null) 'color': color,
        if (favorite != null) 'favorite': favorite,
        if (tags != null) 'tags': tags,
      };

  JournalEntry copyWith({
    String? id,
    String? time,
    String? text,
    String? image,
    String? mood,
    String? color,
    bool? favorite,
    List<String>? tags,
    bool clearColor = false,
    bool clearImage = false,
  }) {
    return JournalEntry(
      id: id ?? this.id,
      time: time ?? this.time,
      text: text ?? this.text,
      image: clearImage ? null : (image ?? this.image),
      mood: mood ?? this.mood,
      color: clearColor ? null : (color ?? this.color),
      favorite: favorite ?? this.favorite,
      tags: tags ?? this.tags,
    );
  }

  /// v120 `mergeBackup.js` içindeki `sameContent` kuralının birebir karşılığı.
  bool sameContent(JournalEntry other) {
    return time == other.time &&
        text == other.text &&
        image == other.image &&
        mood == other.mood &&
        color == other.color &&
        favorite == other.favorite &&
        _tagsEqual(tags ?? const <String>[], other.tags ?? const <String>[]);
  }

  static bool _tagsEqual(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is JournalEntry &&
            other.id == id &&
            other.time == time &&
            other.text == text &&
            other.image == image &&
            other.mood == mood &&
            other.color == color &&
            other.favorite == favorite &&
            _tagsEqual(
                other.tags ?? const <String>[], tags ?? const <String>[]));
  }

  @override
  int get hashCode => Object.hash(
        id,
        time,
        text,
        image,
        mood,
        color,
        favorite,
        Object.hashAll(tags ?? const <String>[]),
      );

  /// Hata/log çıktısında not içeriği sızdırılmasın: yalnızca kimlik ve zaman.
  @override
  String toString() => 'JournalEntry($id, $time)';
}

typedef JournalEntries = Map<String, List<JournalEntry>>;
