part of '../calendar_modal.dart';

extension _CalendarGrid on _CalendarModalState {
  List<Widget> _calendarBody(BuildContext context, ThemeTokens t) {
    final int firstWeekday = _month.weekday - 1;
    final int daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final int cells = ((firstWeekday + daysInMonth) / 7).ceil() * 7;
    final DateTime today = now();
    final DateTime todayMidnight = DateTime(today.year, today.month, today.day);
    final bool currentMonth =
        _month.year == today.year && _month.month == today.month;
    final List<String> weekdayLabels =
        DateLabels.weekdays[widget.language] ?? DateLabels.weekdays['en']!;
    final MaterialLocalizations loc = MaterialLocalizations.of(context);
    final TextStyle monthStyle =
        Theme.of(context).textTheme.titleLarge?.copyWith(
          color: t.dateText,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ) ??
        const TextStyle(
          color: Colors.white,
          fontFamily: 'Outfit',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        );

    return <Widget>[
      Row(
        children: <Widget>[
          _arrowButton(
            t,
            key: const Key('calendar_prev_month'),
            icon: Icons.chevron_left_rounded,
            label: loc.previousPageTooltip,
            onPressed: () => _shiftMonth(-1),
          ),
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: MemoriaGeometry.minimumTouchTarget,
              ),
              child: InkWell(
                key: const Key('calendar_month_title'),
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.modalRadiusCompact * .5,
                ),
                onTap: _openYearPicker,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              '${DateLabels.monthName(_month.month, widget.language)} ${_month.year}',
                              textAlign: TextAlign.center,
                              style: monthStyle,
                            ),
                          ),
                          if (widget.embedded) ...<Widget>[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.expand_more_rounded,
                              size: 17,
                              color: t.secondaryText,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      if (_monthNotes > 0)
                        Text(
                          _s.totalMemories(_monthNotes),
                          style: TextStyle(
                            color: t.secondaryText,
                            fontFamily: 'Outfit',
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          _arrowButton(
            t,
            key: const Key('calendar_next_month'),
            icon: Icons.chevron_right_rounded,
            label: loc.nextPageTooltip,
            onPressed: () => _shiftMonth(1),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Row(
        children: <Widget>[
          for (int index = 0; index < weekdayLabels.length; index++)
            Expanded(
              child: Center(
                child: Text(
                  weekdayLabels[index].toUpperCase(),
                  style: TextStyle(
                    // accentEdge dekoratif kenar içindir; metinde foreground
                    // kullanılır (glass 2.78:1 → 5.06:1).
                    color: index >= 5 ? t.foreground : t.secondaryText,
                    fontFamily: 'Outfit',
                    fontSize: 11,
                    fontWeight: index >= 5 ? FontWeight.w700 : FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 4),
      _animatedGrid(
        context,
        GridView.builder(
          key: const Key('calendar_month_grid'),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 46,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemCount: cells,
          itemBuilder: (BuildContext context, int index) {
            final int day = index - firstWeekday + 1;
            if (day < 1 || day > daysInMonth) {
              return const SizedBox.shrink();
            }
            final DateTime date = DateTime(_month.year, _month.month, day);
            final String key = JournalDateUtils.key(date);
            final List<JournalEntry> dayEntries =
                widget.entries[key] ?? const <JournalEntry>[];
            final int count = dayEntries.length;
            final bool hasNotes = count > 0;
            final bool hasPhoto = dayEntries.any(
              (JournalEntry e) => e.image != null,
            );
            final bool selected = key == widget.selectedDateKey;
            final bool isToday = date.isAtSameMomentAs(todayMidnight);
            final bool isWeekend = date.weekday >= DateTime.saturday;
            final bool isFuture =
                currentMonth &&
                date.isAfter(todayMidnight) &&
                !hasNotes &&
                !isToday;
            return _dayCell(
              t: t,
              key: key,
              day: day,
              date: date,
              count: count,
              hasNotes: hasNotes,
              hasPhoto: hasPhoto,
              selected: selected,
              isToday: isToday,
              isWeekend: isWeekend,
              isFuture: isFuture,
            );
          },
        ),
      ),
      if (!widget.embedded) ...<Widget>[
        const SizedBox(height: 6),
        Text(
          _s.calendarHint,
          key: const Key('calendar_nav_hint'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: t.secondaryText,
            fontFamily: 'Outfit',
            fontSize: 11,
            height: 1.4,
          ),
        ),
      ],
      const SizedBox(height: 8),
      _footer(t),
    ];
  }

  Widget _dayCell({
    required ThemeTokens t,
    required String key,
    required int day,
    required DateTime date,
    required int count,
    required bool hasNotes,
    required bool hasPhoto,
    required bool selected,
    required bool isToday,
    required bool isWeekend,
    required bool isFuture,
  }) {
    final Color accent = t.highlight;
    final bool solidSelection = selected && t.id == 'blossom';
    final Color indicatorColor = selected
        ? _selectedTextColor(t)
        : t.foreground;

    Color background = Colors.transparent;
    Color? borderColor;
    double borderWidth = 1;
    List<BoxShadow>? shadows;

    if (isToday && !selected) {
      borderColor = t.accentStrong;
    } else if (solidSelection) {
      background = t.sendBg;
      borderColor = t.accentStrong;
    } else if (selected) {
      background = accent.withValues(alpha: t.id == 'dim' ? .25 : .18);
      borderColor = t.accentStrong.withValues(alpha: .9);
      borderWidth = 1.5;
      shadows = <BoxShadow>[
        _softShadow(t),
        BoxShadow(
          color: accent.withValues(alpha: .12),
          blurRadius: 8,
          spreadRadius: 2,
        ),
      ];
    } else if (count >= 4) {
      background = accent.withValues(alpha: .14);
      borderColor = accent.withValues(alpha: .55);
      borderWidth = 1.5;
      shadows = <BoxShadow>[
        _softShadow(t),
        BoxShadow(color: accent.withValues(alpha: .16), blurRadius: 10),
      ];
    } else if (count >= 2) {
      background = accent.withValues(alpha: .10);
      borderColor = accent.withValues(alpha: .42);
      shadows = <BoxShadow>[
        _softShadow(t),
        BoxShadow(color: accent.withValues(alpha: .14), blurRadius: 6),
      ];
    } else if (hasNotes) {
      background = accent.withValues(alpha: .07);
      borderColor = accent.withValues(alpha: .30);
    } else if (isWeekend) {
      background = accent.withValues(alpha: .04);
      borderColor = accent.withValues(alpha: .16);
    }

    Color textColor = t.dateText;
    if (selected) {
      textColor = _selectedTextColor(t);
    } else if (isToday) {
      textColor = t.foreground;
    } else if (hasNotes) {
      textColor = t.dateText;
    } else if (isWeekend) {
      textColor = t.foreground;
    }

    final List<String> ariaParts = <String>[
      '$day',
      DateLabels.monthName(_month.month, widget.language),
      '${_month.year}',
      if (isToday) _s.today,
      if (selected) _s.calendarSelected,
      if (hasNotes) _s.calendarDayNoteCount(count),
      if (hasPhoto) _s.calendarPhotoLabel,
    ];

    return Semantics(
      label: ariaParts.join(', '),
      selected: selected,
      button: true,
      container: true,
      child: GestureDetector(
        key: Key('calendar_day_$key'),
        behavior: HitTestBehavior.opaque,
        onTap: () {
          // Vite `swipedRef`: kaydırmadan hemen sonraki gün dokunuşu yok sayılır.
          if (_tapSuppressed) return;
          MemoriaFeedback.light();
          widget.onSelected(key);
        },
        // Vite `aria-label` yalnızca üretilen etikettir; görsel metnin
        // semantik facilere eklenmesini engelle (aynı gün two kez okunmasın).
        child: ExcludeSemantics(
          child: Opacity(
            opacity: isFuture && !solidSelection ? (isWeekend ? .9 : .84) : 1,
            child: Container(
              key: Key('calendar_cell_$key'),
              width: double.infinity,
              constraints: const BoxConstraints(
                minHeight: MemoriaGeometry.minimumTouchTarget,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(14),
                border: borderColor == null
                    ? null
                    : Border.all(color: borderColor, width: borderWidth),
                boxShadow: shadows,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        '$day',
                        style: TextStyle(
                          color: textColor,
                          fontFamily: 'Outfit',
                          fontSize: 14,
                          fontWeight: selected || isToday || hasNotes
                              ? FontWeight.w700
                              : (isWeekend ? FontWeight.w600 : FontWeight.w500),
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      SizedBox(
                        height: 7,
                        child: _countIndicator(key, count, indicatorColor),
                      ),
                    ],
                  ),
                  if (hasPhoto)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: ExcludeSemantics(
                        child: Icon(
                          Icons.photo_camera,
                          key: Key('calendar_photo_badge_$key'),
                          size: 9,
                          color: indicatorColor,
                        ),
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

  Widget _countIndicator(String key, int count, Color color) {
    if (count >= 4) {
      return Text(
        '✦',
        key: Key('calendar_indicator_many_$key'),
        style: TextStyle(
          color: color,
          fontFamily: 'Outfit',
          fontSize: 9,
          height: 1,
        ),
      );
    }
    if (count >= 2) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          _dot(Key('calendar_indicator_two_0_$key'), 4, color, 1),
          const SizedBox(width: 2.5),
          _dot(Key('calendar_indicator_two_1_$key'), 4, color, .7),
        ],
      );
    }
    if (count == 1) {
      return _dot(Key('calendar_indicator_one_$key'), 4.5, color, 1);
    }
    return const SizedBox.shrink();
  }

  Widget _dot(Key key, double size, Color color, double opacity) => Container(
    key: key,
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: opacity),
      shape: BoxShape.circle,
    ),
  );

  /// Seçili gün / gösterge dolgusunun üzerinde kontrastı garanti edilen yazı.
  Color _selectedTextColor(ThemeTokens t) => t.id == 'blossom'
      ? Colors.white
      : ThemeAccents.accessibleAccentFill(t.id).color;

  Widget _yearGrid(BuildContext context, ThemeTokens t) {
    final List<int> years = <int>[
      for (int y = _decadeStart; y < _decadeStart + 12; y++) y,
    ];
    final int currentYear = now().year;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            _arrowButton(
              t,
              key: const Key('calendar_prev_decade'),
              icon: Icons.chevron_left_rounded,
              onPressed: () => _shiftDecade(-12),
            ),
            Expanded(
              child: Text(
                '$_decadeStart – ${_decadeStart + 11}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: t.dateText,
                  fontFamily: 'Outfit',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _arrowButton(
              t,
              key: const Key('calendar_next_decade'),
              icon: Icons.chevron_right_rounded,
              onPressed: () => _shiftDecade(12),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _s.selectYear,
          style: TextStyle(
            color: t.secondaryText,
            fontFamily: 'Outfit',
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 8),
        _animatedGrid(
          context,
          GridView.builder(
            key: const Key('calendar_year_grid'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisExtent: 44,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: years.length,
            itemBuilder: (BuildContext context, int index) {
              final int year = years[index];
              final bool selected = year == _month.year;
              final bool solidSelection = selected && t.id == 'blossom';
              final bool current = year == currentYear;
              final Color borderColor = selected
                  ? t.accentStrong
                  : (current ? t.accentBorder : t.navBorder);
              final Color background = selected
                  ? (solidSelection ? t.sendBg : t.accentSoft)
                  : (current ? t.entryBg : Colors.transparent);
              final String label =
                  '$year'
                  '${current ? ', ${_s.calendarCurrentYear}' : ''}'
                  '${selected ? ', ${_s.calendarSelected}' : ''}';
              return Semantics(
                label: label,
                selected: selected,
                button: true,
                container: true,
                // Vite `aria-label` yalnızca üretilen etikettir; görsel yıl
                // metninin semantik facilere eklenmesini engelle.
                child: ExcludeSemantics(
                  child: Container(
                    key: Key('calendar_year_cell_$year'),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(
                        MemoriaGeometry.modalRadiusCompact * .6,
                      ),
                      border: Border.all(
                        color: borderColor,
                        width: selected ? 1.5 : 1,
                      ),
                      boxShadow: selected && !solidSelection
                          ? <BoxShadow>[
                              BoxShadow(
                                color: t.highlight.withValues(alpha: .12),
                                blurRadius: 6,
                                spreadRadius: 2,
                              ),
                              _softShadow(t),
                            ]
                          : null,
                    ),
                    child: InkWell(
                      key: Key('calendar_year_$year'),
                      borderRadius: BorderRadius.circular(
                        MemoriaGeometry.modalRadiusCompact * .6,
                      ),
                      onTap: () => _selectYear(year),
                      child: Center(
                        child: Text(
                          '$year',
                          style: TextStyle(
                            color: selected
                                ? (solidSelection
                                      ? _selectedTextColor(t)
                                      : t.accentStrong)
                                : t.extras.modalText,
                            fontFamily: 'Outfit',
                            fontSize: 14,
                            fontWeight: selected
                                ? FontWeight.w700
                                : (current ? FontWeight.w600 : FontWeight.w500),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('calendar_back_to_month'),
            onPressed: _closeYearPicker,
            icon: Icon(Icons.arrow_back_rounded, size: 16, color: t.highlight),
            label: Text(
              DateLabels.monthName(_month.month, widget.language),
              style: TextStyle(
                color: t.highlight,
                fontFamily: 'Outfit',
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
