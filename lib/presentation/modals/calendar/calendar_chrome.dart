part of '../calendar_modal.dart';

extension _CalendarChrome on _CalendarModalState {
  Widget _animatedGrid(BuildContext context, Widget child) {
    final bool reduced = reduceMotion(context);
    final Curve curve = motionCurve(context, smoothOutCurve);
    // Yatay kayma mesafesi takvim hücresi token'ından türetilir (eski 14 px).
    const double slideDistance = MemoriaGeometry.calendarCell / 3;
    return AnimatedBuilder(
      animation: _gridController,
      child: child,
      builder: (BuildContext context, Widget? grid) {
        final double progress = reduced ? 1 : _gridController.value;
        final double eased = curve.transform(progress);
        Offset offset = Offset.zero;
        double scale = 1;
        if (!reduced) {
          switch (_slideDir) {
            case _CalendarSlide.next:
              offset = Offset(slideDistance * (1 - eased), 0);
              break;
            case _CalendarSlide.prev:
              offset = Offset(-slideDistance * (1 - eased), 0);
              break;
            case _CalendarSlide.fade:
              scale = 0.985 + 0.015 * eased;
              break;
          }
        }
        return Opacity(
          opacity: reduced ? 1 : 0.4 + 0.6 * eased,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.translationValues(offset.dx, offset.dy, 0)
              ..scaleByDouble(scale, scale, 1.0, 1.0),
            child: grid ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }

  /// Kart yüzeylerinde kullanılan yumuşak, temadan gelen gölge.
  BoxShadow _softShadow(ThemeTokens t) => BoxShadow(
    color: t.cardShadowFocus.withValues(alpha: .45),
    blurRadius: MemoriaGeometry.modalPadding * .5,
    offset: const Offset(0, 2),
  );

  Widget _pdfStatusBanner(ThemeTokens t, String message) {
    final bool error = _pdfBusy
        ? false
        : (widget.pdfError ?? _pdfError) != null;
    return Semantics(
      container: true,
      liveRegion: true,
      label: message,
      child: ExcludeSemantics(
        child: Container(
          key: const Key('calendar_pdf_status'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: error ? t.highlight.withValues(alpha: .12) : t.entryBg,
            borderRadius: BorderRadius.circular(
              MemoriaGeometry.modalRadiusCompact * .5,
            ),
            border: Border.all(
              color: error
                  ? t.highlight.withValues(alpha: .35)
                  : t.extras.modalInputBorder,
            ),
            boxShadow: <BoxShadow>[_softShadow(t)],
          ),
          child: Row(
            children: <Widget>[
              if (_pdfBusy)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    valueColor: AlwaysStoppedAnimation<Color>(t.highlight),
                  ),
                ),
              if (_pdfBusy) const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  key: const Key('calendar_pdf_status_text'),
                  style: TextStyle(
                    color: error ? t.extras.modalText : t.secondaryText,
                    fontFamily: 'Outfit',
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ThemeTokens t) {
    final TextStyle titleStyle =
        Theme.of(context).textTheme.titleLarge?.copyWith(
          color: t.extras.modalText,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ) ??
        const TextStyle(
          color: Colors.white,
          fontFamily: 'Outfit',
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        );
    return Container(
      padding: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.extras.cardHeaderBorder)),
      ),
      child: Row(
        children: <Widget>[
          Semantics(
            excludeSemantics: true,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.modalRadiusCompact * .5,
                ),
                border: Border.all(color: t.extras.modalBorder),
                boxShadow: <BoxShadow>[_softShadow(t)],
              ),
              child: Icon(
                Icons.calendar_month_outlined,
                size: 17,
                color: t.accentStrong,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(_s.goToDate, style: titleStyle)),
          if (!widget.embedded)
            SizedBox(
              width: MemoriaGeometry.modalCloseHit,
              height: MemoriaGeometry.modalCloseHit,
              child: Semantics(
                button: true,
                label: _s.close,
                child: ExcludeSemantics(
                  child: IconButton(
                    key: const Key('calendar_close'),
                    padding: EdgeInsets.zero,
                    tooltip: _s.close,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: t.foreground,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _footer(ThemeTokens t) {
    final Widget summary = _footerButton(
      t,
      key: const Key('calendar_month_summary'),
      icon: Icons.view_agenda_outlined,
      label: _s.monthSummary,
      onPressed: () {
        widget.onSelected(
          JournalDateUtils.key(DateTime(_month.year, _month.month, 1)),
        );
        widget.onMonthSummary?.call();
      },
    );
    final Widget today = _footerButton(
      t,
      key: const Key('calendar_today'),
      icon: Icons.today_outlined,
      label: _s.todayBtn,
      onPressed: _selectToday,
    );
    final Widget? pdf = widget.onExportPdf == null ? null : _pdfFooterButton(t);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool stacked = pdf != null && constraints.maxWidth < 340;
        final Widget actions = Row(
          children: <Widget>[
            Expanded(child: summary),
            if (pdf != null) ...<Widget>[
              const SizedBox(width: 8),
              Expanded(child: pdf),
            ],
            if (!stacked) ...<Widget>[
              const SizedBox(width: 8),
              Expanded(child: today),
            ],
          ],
        );
        if (!stacked) return actions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[actions, const SizedBox(height: 8), today],
        );
      },
    );
  }

  Widget _pdfFooterButton(ThemeTokens t) {
    final String label = _pdfBusy
        ? _s.pdfPreparing
        : _s.calendarPdfLabel(_shortMonthName);
    return Semantics(
      button: true,
      enabled: !_pdfBusy,
      label: label,
      child: Material(
        color: _pdfBusy
            ? t.entryBg.withValues(alpha: t.entryBg.a * .7)
            : t.entryBg,
        borderRadius: BorderRadius.circular(
          MemoriaGeometry.modalRadiusCompact * .6,
        ),
        elevation: 0,
        child: InkWell(
          key: const Key('calendar_pdf_export'),
          borderRadius: BorderRadius.circular(
            MemoriaGeometry.modalRadiusCompact * .6,
          ),
          onTap: _pdfBusy ? null : _handleExportPdf,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.modalRadiusCompact * .6,
              ),
              border: Border.all(color: t.extras.cardHeaderBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (_pdfBusy)
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(t.highlight),
                    ),
                  )
                else
                  Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 15,
                    color: t.highlight,
                  ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    widget.embedded && !_pdfBusy ? 'PDF' : label,
                    key: const Key('calendar_pdf_button_label'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: t.entryText,
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _arrowButton(
    ThemeTokens t, {
    required Key key,
    required IconData icon,
    required VoidCallback onPressed,
    String? label,
  }) {
    final String tooltip =
        label ??
        (key == const Key('calendar_prev_month') ||
                key == const Key('calendar_prev_decade')
            ? MaterialLocalizations.of(context).previousPageTooltip
            : MaterialLocalizations.of(context).nextPageTooltip);
    return SizedBox(
      width: MemoriaGeometry.minimumTouchTarget,
      height: MemoriaGeometry.minimumTouchTarget,
      child: Semantics(
        button: true,
        label: tooltip,
        child: ExcludeSemantics(
          child: IconButton(
            key: key,
            padding: EdgeInsets.zero,
            tooltip: tooltip,
            onPressed: onPressed,
            icon: Icon(icon, color: t.foreground, size: 22),
          ),
        ),
      ),
    );
  }

  Widget _footerButton(
    ThemeTokens t, {
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: t.entryBg,
        borderRadius: BorderRadius.circular(
          MemoriaGeometry.modalRadiusCompact * .6,
        ),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(
            MemoriaGeometry.modalRadiusCompact * .6,
          ),
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.modalRadiusCompact * .6,
              ),
              border: Border.all(color: t.extras.cardHeaderBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 15, color: t.highlight),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: t.entryText,
                      fontFamily: 'Outfit',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
