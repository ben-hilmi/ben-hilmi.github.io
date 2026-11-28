import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/date_labels.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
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
    this.onSelectedEntry,
    this.viewState,
    this.onViewStateChanged,
  });

  final JournalEntries entries;
  final ThemeTokens tokens;
  final AppStrings strings;
  final String language;
  final ValueChanged<String> onSelectedDate;
  final void Function(String dateKey, String entryId)? onSelectedEntry;
  final SearchViewState? viewState;
  final ValueChanged<SearchViewState>? onViewStateChanged;

  @override
  State<SearchModal> createState() => _SearchModalState();
}

typedef SearchViewState = ({String query, double offset, int limit});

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
  static final List<int> _sourceRunes = _accentedSource.runes.toList(
    growable: false,
  );

  late final TextEditingController _controller = TextEditingController(
    text: widget.viewState?.query,
  );
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: _savedOffset,
    keepScrollOffset: false,
  );
  late double _savedOffset = widget.viewState?.offset ?? 0;
  final FocusNode _focus = FocusNode();
  late int _limit = widget.viewState?.limit ?? _pageSize;
  late List<_IndexedEntry> _index;

  @override
  void initState() {
    super.initState();
    _rebuildIndex();
    _scroll.addListener(() => _savedOffset = _scroll.offset);
    // Vite: data-autofocus — modal açılır açılmaz arama alanına odaklanılır.
    if (_controller.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant SearchModal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.entries, widget.entries)) _rebuildIndex();
  }

  @override
  void dispose() {
    widget.onViewStateChanged?.call((
      query: _controller.text,
      offset: _savedOffset,
      limit: _limit,
    ));
    _scroll.dispose();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _queryChanged(String _) {
    _savedOffset = 0;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _limit = _pageSize);
  }

  void _clearQuery() {
    _controller.clear();
    _queryChanged('');
    _focus.requestFocus();
  }

  void _rebuildIndex() {
    final List<_IndexedEntry> index = <_IndexedEntry>[];
    for (final MapEntry<String, List<JournalEntry>> day
        in widget.entries.entries) {
      for (final JournalEntry entry in day.value) {
        index.add(
          _IndexedEntry(
            _SearchResult(day.key, entry),
            _normalize(entry.text),
            _normalize(entry.mood ?? ''),
            index.length,
          ),
        );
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
      spans.add(
        TextSpan(
          text: text.substring(index, index + needle.length),
          style: TextStyle(
            color: widget.tokens.foreground,
            backgroundColor: widget.tokens.accentSoft,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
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
                  fontFamily: 'Outfit',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            SizedBox(
              width: MemoriaGeometry.modalCloseHit,
              height: MemoriaGeometry.modalCloseHit,
              child: Semantics(
                button: true,
                label: s.close,
                child: ExcludeSemantics(
                  child: IconButton(
                    key: const Key('search_close'),
                    tooltip: s.close,
                    onPressed: () {
                      MemoriaFeedback.kind(FeedbackKind.nav);
                      Navigator.of(context).pop();
                    },
                    icon: Icon(Icons.close_rounded, color: t.foreground),
                  ),
                ),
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
          onChanged: _queryChanged,
          style: TextStyle(
            color: t.extras.modalInputText,
            fontFamily: 'Outfit',
            fontSize: 15,
          ),
          decoration: InputDecoration(
            hintText: s.searchPlaceholder,
            hintStyle: TextStyle(
              color: t.inputPlaceholder,
              fontFamily: 'Outfit',
            ),
            prefixIcon: Icon(Icons.search_rounded, color: t.secondaryText),
            suffixIcon: query.isEmpty
                ? null
                : IconButton(
                    key: const Key('search_clear'),
                    tooltip: s.searchClear,
                    onPressed: _clearQuery,
                    icon: Icon(Icons.close_rounded, color: t.secondaryText),
                  ),
            filled: true,
            fillColor: t.extras.modalInputBg,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.modalRadiusCompact * .7,
              ),
              borderSide: BorderSide(color: t.extras.modalInputBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.modalRadiusCompact * .7,
              ),
              borderSide: BorderSide(color: t.inputFocusBorder),
            ),
          ),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: motionDuration(context, MemoriaGeometry.toastIn),
          switchInCurve: motionCurve(context, smoothOutCurve),
          switchOutCurve: motionCurve(context, Curves.easeIn),
          child: !hasQuery
              ? Semantics(
                  key: const ValueKey<String>('search_state_empty_query'),
                  liveRegion: true,
                  container: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Text(
                      s.searchNoQuery,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.secondaryText,
                        fontFamily: 'Outfit',
                        fontSize: 13,
                      ),
                    ),
                  ),
                )
              : results.isEmpty
              ? Semantics(
                  key: const ValueKey<String>('search_state_no_result'),
                  liveRegion: true,
                  container: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Text(
                      s.searchNoResult(query.trim()),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: t.secondaryText,
                        fontFamily: 'Outfit',
                        fontSize: 13,
                      ),
                    ),
                  ),
                )
              : ConstrainedBox(
                  key: ValueKey<String>('search_results_${results.length}'),
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * 0.6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Semantics(
                        liveRegion: true,
                        container: true,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            s.notesCount(results.length),
                            style: TextStyle(
                              color: t.secondaryText,
                              fontFamily: 'Outfit',
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          controller: _scroll,
                          key: const Key('search_results'),
                          itemCount: results.length <= _limit
                              ? results.length
                              : _limit + 1,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (BuildContext context, int index) {
                            if (index == _limit) {
                              return SizedBox(
                                height: MemoriaGeometry.minimumTouchTarget,
                                child: Center(
                                  child: TextButton(
                                    key: const Key('search_load_more'),
                                    onPressed: () {
                                      MemoriaFeedback.kind(FeedbackKind.nav);
                                      setState(() => _limit += _pageSize);
                                    },
                                    child: Text(s.loadMore),
                                  ),
                                ),
                              );
                            }
                            final _IndexedEntry result = results[index];
                            final String label = DateLabels.format(
                              result.result.dateKey,
                              widget.language,
                            );
                            return _ResultTile(
                              dateKey: result.result.dateKey,
                              label: label,
                              time: result.result.entry.time,
                              spans: _highlight(result, needle),
                              tokens: t,
                              onTap: () {
                                MemoriaFeedback.kind(FeedbackKind.tap);
                                widget.onSelectedDate(result.result.dateKey);
                                widget.onSelectedEntry?.call(
                                  result.result.dateKey,
                                  result.result.entry.id,
                                );
                                Navigator.of(context)
                                    .pop(result.result.dateKey);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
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
    final String plain = spans.map((TextSpan s) => s.text ?? '').join();
    final String semanticLabel = <String>[
      label,
      if (time.isNotEmpty) time,
      plain,
    ].join(', ');
    return Semantics(
      button: true,
      label: semanticLabel,
      container: true,
      child: ExcludeSemantics(
        child: Material(
          color: tokens.noteBackground,
          borderRadius: BorderRadius.circular(
            MemoriaGeometry.modalRadiusCompact * .7,
          ),
          elevation: 0,
          child: InkWell(
            key: Key('search_result_$dateKey'),
            borderRadius: BorderRadius.circular(
              MemoriaGeometry.modalRadiusCompact * .7,
            ),
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(
                minHeight: MemoriaGeometry.minimumTouchTarget,
              ),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.modalRadiusCompact * .7,
                ),
                border: Border.all(color: tokens.extras.cardHeaderBorder),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: tokens.cardShadow,
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 13,
                        color: tokens.entryTime,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: TextStyle(
                          color: tokens.entryTime,
                          fontFamily: 'Outfit',
                          fontSize: 12,
                        ),
                      ),
                      if (time.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 8),
                        Text(
                          time,
                          style: TextStyle(
                            color: tokens.entryTime,
                            fontFamily: 'Outfit',
                            fontSize: 12,
                          ),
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
        ),
      ),
    );
  }
}

// Sonuç kartı gölgesi artık doğrudan tema cardShadow token'ından geliyor.
