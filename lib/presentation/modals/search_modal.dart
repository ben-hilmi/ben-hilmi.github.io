import 'package:flutter/material.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/date_utils.dart';
import '../../data/models/journal_entry.dart';

/// Vite `SearchModal.jsx` karşılığı: not metninde Türkçe'ye duyarlı arama,
/// vurgulu sonuçlar, 60'ar pagination ve sonuca dokunup o güne dönüş.
class SearchModal extends StatefulWidget {
  const SearchModal({
    super.key,
    required this.entries,
    required this.tokens,
    required this.strings,
    required this.language,
    required this.onSelectedDate,
  });

  final JournalEntries entries;
  final ThemeTokens tokens;
  final AppStrings strings;
  final String language;
  final ValueChanged<String> onSelectedDate;

  @override
  State<SearchModal> createState() => _SearchModalState();
}

class _SearchResult {
  const _SearchResult(this.dateKey, this.entry);

  final String dateKey;
  final JournalEntry entry;
}

/// Arama için tek seferde normalize edilmiş girdi kaydı.
class _IndexedEntry {
  const _IndexedEntry(
    this.result,
    this.normalizedText,
    this.normalizedMood,
    this.order,
  );

  final _SearchResult result;
  final String normalizedText;
  final String normalizedMood;

  /// Aynı güne ait girdilerin orijinal sırasını korur (`List.sort` kararsız).
  final int order;
}

class _SearchModalState extends State<SearchModal> {
  static const int _pageSize = 60;

  /// Diakritik katlama tablosu bir kez oluşturulur; her rune için
  /// `source.runes.toList()` çağrısı yapılmaz.
  static const String _asciiFold = 'aaaaaceeeeiiiinooooosuuuyy';
  static const String _accentedSource = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ';
  static final List<int> _sourceRunes =
      _accentedSource.runes.toList(growable: false);

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  int _limit = _pageSize;
  late List<_IndexedEntry> _index;

  @override
  void initState() {
    super.initState();
    _rebuildIndex();
    // Vite: data-autofocus — modal açılır açılmaz arama alanına odaklanılır.
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void didUpdateWidget(covariant SearchModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.entries, widget.entries)) _rebuildIndex();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _rebuildIndex() {
    final List<_IndexedEntry> index = <_IndexedEntry>[];
    for (final MapEntry<String, List<JournalEntry>> day
        in widget.entries.entries) {
      for (final JournalEntry entry in day.value) {
        index.add(_IndexedEntry(
          _SearchResult(day.key, entry),
          _normalize(entry.text),
          _normalize(entry.mood ?? ''),
          index.length,
        ));
      }
    }
    index.sort((_IndexedEntry a, _IndexedEntry b) {
      final int byDate = b.result.dateKey.compareTo(a.result.dateKey);
      return byDate != 0 ? byDate : a.order.compareTo(b.order);
    });
    _index = index;
  }

  /// Vite `normalizeSearch`: küçük harf, Türkçe I/ı/İ/i ve diakritik katlama.
  ///
  /// `İ` önce katlanır; aksi halde `İ.toLowerCase()` `i` + U+0307 üretir ve
  /// normalize metnin uzunluğu değiştiği için `_highlight` dilim indeksleri
  /// bozulur (aralık hatası).
  static String _normalize(String value) {
    final String lower = value.replaceAll('İ', 'i').toLowerCase();
    final String turkishFolded = lower
        .replaceAll('ı', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ü', 'u')
        .replaceAll('ö', 'o')
        .replaceAll('ç', 'c');
    final StringBuffer buffer = StringBuffer();
    for (final int rune in turkishFolded.runes) {
      final int index = _sourceRunes.indexOf(rune);
      buffer.write(index >= 0 ? _asciiFold[index] : String.fromCharCode(rune));
    }
    return buffer.toString();
  }

  List<_IndexedEntry> _results(String needle) {
    if (needle.isEmpty) return const <_IndexedEntry>[];
    final List<_IndexedEntry> results = <_IndexedEntry>[];
    for (final _IndexedEntry item in _index) {
      if (item.normalizedText.contains(needle) ||
          item.normalizedMood.contains(needle)) {
        results.add(item);
      }
    }
    // `_rebuildIndex` zaten azalan tarih sırasıyla hazırlanır; aynı güne ait
    // girdilerin göreli sırası da korunur.
    return results;
  }

  List<TextSpan> _highlight(_IndexedEntry item, String needle) {
    final String text = item.result.entry.text;
    final String normalizedText = item.normalizedText;
    if (needle.isEmpty) return <TextSpan>[TextSpan(text: text)];
    final List<TextSpan> spans = <TextSpan>[];
    int cursor = 0;
    while (true) {
      final int index = normalizedText.indexOf(needle, cursor);
      if (index < 0) break;
      if (index > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, index)));
      }
      spans.add(TextSpan(
        text: text.substring(index, index + needle.length),
        style: TextStyle(
          color: widget.tokens.foreground,
          backgroundColor: widget.tokens.accentSoft,
          fontWeight: FontWeight.w700,
        ),
      ));
      cursor = index + needle.length;
    }
    if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    final AppStrings s = widget.strings;
    final String query = _controller.text;
    final String needle = _normalize(query.trim());
    final List<_IndexedEntry> results = _results(needle);
    final bool hasQuery = query.trim().isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                s.searchTitle,
                style: TextStyle(
                  color: t.dateText,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(
              width: MemoriaGeometry.modalCloseHit,
              height: MemoriaGeometry.modalCloseHit,
              child: IconButton(
                key: const Key('search_close'),
                tooltip: s.close,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: t.foreground),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('search_input'),
          controller: _controller,
          focusNode: _focus,
          cursorColor: t.caret ?? t.highlight,
          onChanged: (_) => setState(() => _limit = _pageSize),
          style: TextStyle(color: t.extras.inputText, fontSize: 15),
          decoration: InputDecoration(
            hintText: s.searchPlaceholder,
            hintStyle: TextStyle(color: t.inputPlaceholder),
            prefixIcon: Icon(Icons.search_rounded, color: t.secondaryText),
            filled: true,
            fillColor: t.extras.modalInputBg,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: t.extras.modalInputBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: t.inputFocusBorder),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (!hasQuery)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Text(
              s.searchNoQuery,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.secondaryText, fontSize: 13),
            ),
          )
        else if (results.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Text(
              s.searchNoResult(query.trim()),
              textAlign: TextAlign.center,
              style: TextStyle(color: t.secondaryText, fontSize: 13),
            ),
          )
        else
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.6,
            ),
            child: ListView.separated(
              shrinkWrap: true,
              key: const Key('search_results'),
              itemCount: results.length < _limit ? results.length : _limit + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int index) {
                if (index == _limit) {
                  return TextButton(
                    key: const Key('search_load_more'),
                    onPressed: () => setState(() => _limit += _pageSize),
                    child: Text(s.loadMore),
                  );
                }
                final _IndexedEntry result = results[index];
                final DateTime date =
                    JournalDateUtils.parse(result.result.dateKey);
                final String label =
                    '${DateLabels.monthName(date.month, widget.language)} '
                    '${date.day}, ${date.year}';
                return _ResultTile(
                  dateKey: result.result.dateKey,
                  label: label,
                  time: result.result.entry.time,
                  spans: _highlight(result, needle),
                  tokens: t,
                  onTap: () {
                    widget.onSelectedDate(result.result.dateKey);
                    Navigator.of(context).pop(result.result.dateKey);
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.dateKey,
    required this.label,
    required this.time,
    required this.spans,
    required this.tokens,
    required this.onTap,
  });

  final String dateKey;
  final String label;
  final String time;
  final List<TextSpan> spans;
  final ThemeTokens tokens;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tokens.entryBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('search_result_$dateKey'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.calendar_today_outlined,
                      size: 13, color: tokens.entryTime),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: TextStyle(color: tokens.entryTime, fontSize: 12),
                  ),
                  if (time.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 8),
                    Text(
                      time,
                      style: TextStyle(color: tokens.entryTime, fontSize: 12),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              RichText(
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(
                  style: TextStyle(
                    color: tokens.entryText,
                    fontSize: 14,
                    fontFamily: 'Outfit',
                  ),
                  children: spans,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
