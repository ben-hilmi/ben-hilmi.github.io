import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/entry_accents.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/motion.dart';
import '../../core/utils/presentation_preferences.dart';
import '../../data/models/journal_entry.dart';
import 'day_entry_menu.dart';
import 'deck_widgets.dart';
import 'journal_photo.dart';
import 'storage_error_notice.dart';

class EntryTile extends StatefulWidget {
  const EntryTile({
    super.key,
    required this.entry,
    required this.tokens,
    required this.isFocused,
    this.isHighlighted = false,
    this.showRail = false,
    required this.onDelete,
    required this.onEditEntry,
    required this.onColorChanged,
    required this.onCopyEntry,
    required this.strings,
    this.onControlPointerDown,
    this.controlsVisible,
  });

  final JournalEntry entry;
  final PointerDownEventListener? onControlPointerDown;
  final ValueListenable<bool>? controlsVisible;
  final ThemeTokens tokens;
  final bool isFocused;
  final bool isHighlighted;
  final bool showRail;
  final void Function(JournalEntry entry)? onDelete;
  final void Function(JournalEntry entry)? onEditEntry;
  final void Function(JournalEntry entry, String? color)? onColorChanged;
  final void Function(JournalEntry entry)? onCopyEntry;
  final AppStrings strings;

  @override
  State<EntryTile> createState() => _EntryTileState();
}

class _EntryTileState extends State<EntryTile> {
  final GlobalKey _menuButtonKey = GlobalKey();

  JournalEntry get _entry => widget.entry;
  ThemeTokens get _tokens => widget.tokens;

  /// Vite `DayEntryList` options butonu: yalnızca odaklı kartta görünür.
  void _openMenu() {
    final BuildContext? buttonContext = _menuButtonKey.currentContext;
    if (buttonContext == null) return;
    final RenderBox box = buttonContext.findRenderObject()! as RenderBox;
    final Offset global = box.localToGlobal(Offset.zero);
    final Rect rect = global & box.size;
    showDayEntryMenu(
      context: buttonContext,
      tokens: _tokens,
      strings: widget.strings,
      entry: _entry,
      buttonRect: rect,
      onColorSelected: (String? color) =>
          widget.onColorChanged?.call(_entry, color),
      onEdit: () => widget.onEditEntry?.call(_entry),
      onCopy: () => widget.onCopyEntry?.call(_entry),
      onDelete: () => widget.onDelete?.call(_entry),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
    valueListenable: PresentationPreferences.noteAppearance,
    builder: (BuildContext context, String mode, Widget? child) =>
        _buildEntry(context, mode == 'plain'),
  );

  Widget _buildEntry(BuildContext context, bool plain) {
    final ThemeTokens tokens = _tokens;
    final JournalEntry entry = _entry;
    final Color? tint = entry.color == null
        ? null
        : EntryAccent.background(entry.color, tokens);
    final Color accent = EntryAccent.of(entry.color)?.rail ?? tokens.highlight;
    final bool hasSideBySide = entry.image != null && entry.text.isNotEmpty;

    // Vite `.day-card-entry.memory-highlight`: accentSoft zemin + 4px ring.
    final Widget tile = AnimatedContainer(
      key: widget.isHighlighted ? const Key('memory_highlighted_entry') : null,
      duration: motionDuration(context, MemoriaGeometry.memoryReveal),
      curve: motionCurve(context, smoothOutCurve),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(
        color: widget.isHighlighted
            ? tokens.accentSoft
            : plain
            ? Colors.transparent
            : tint ?? tokens.noteBackground,
        borderRadius: BorderRadius.circular(plain ? 0 : 18),
        border: Border.all(
          color: plain
              ? Colors.transparent
              : widget.isHighlighted
              ? tokens.highlight.withValues(alpha: 0.85)
              : entry.color != null
              ? accent.withValues(alpha: 0.35)
              : tokens.entryBorder,
          width: widget.isHighlighted ? MemoriaGeometry.focusBorderWidth : 1,
        ),
        boxShadow: widget.isHighlighted
            ? <BoxShadow>[
                BoxShadow(
                  color: tokens.highlight.withValues(alpha: 0.22),
                  blurRadius: MemoriaGeometry.shadowBlurLg,
                  spreadRadius: 4,
                  offset: const Offset(0, MemoriaGeometry.shadowOffsetLg),
                ),
              ]
            : null,
      ),
      child: Stack(
        children: <Widget>[
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: widget.isFocused
                  ? MemoriaGeometry.minimumTouchTarget
                  : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Vite `day-entry-header`: saat + ruh hali + (odaklıysa) menü.
                Row(
                  children: <Widget>[
                    Text(
                      entry.time,
                      style: TextStyle(
                        color: tokens.entryTime,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                    if (entry.mood != null) ...<Widget>[
                      const SizedBox(width: 8),
                      Text(entry.mood!, style: const TextStyle(fontSize: 12.5)),
                    ],
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 6),
                if (hasSideBySide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _EntryImage(
                        data: entry.image!,
                        tokens: tokens,
                        sideBySide: true,
                        onTap: () => showImageLightbox(context, entry.image!),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: _body(tokens, entry.text)),
                    ],
                  )
                else ...<Widget>[
                  if (entry.image != null) ...<Widget>[
                    _EntryImage(
                      data: entry.image!,
                      tokens: tokens,
                      sideBySide: false,
                      onTap: () => showImageLightbox(context, entry.image!),
                    ),
                    if (entry.text.isNotEmpty) const SizedBox(height: 8),
                  ],
                  if (entry.text.isNotEmpty)
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: widget.isFocused && entry.image == null ? 30 : 0,
                      ),
                      child: _body(tokens, entry.text),
                    ),
                ],
              ],
            ),
          ),
          if (widget.isFocused)
            PositionedDirectional(
              end: 0,
              top: 0,
              child: DeckControlVisibility(
                visible: widget.controlsVisible,
                child: Semantics(
                  button: true,
                  label: widget.strings.settingsMoreOptions,
                  child: Listener(
                    onPointerDown: widget.onControlPointerDown,
                    child: GestureDetector(
                      key: _menuButtonKey,
                      behavior: HitTestBehavior.opaque,
                      onTap: _openMenu,
                      child: SizedBox(
                        width: MemoriaGeometry.minimumTouchTarget,
                        height: MemoriaGeometry.minimumTouchTarget,
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Icon(
                            Icons.more_horiz_rounded,
                            key: const Key('entry-options-btn'),
                            size: 20,
                            color: tokens.id == 'blossom'
                                ? tokens.navigationIcon
                                : tokens.extras.iconStroke,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (!plain) return tile;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        if (widget.showRail)
          Positioned.fill(
            bottom: -14,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _NoteRail(tokens.highlight.withValues(alpha: .32)),
              ),
            ),
          ),
        tile,
        Positioned(
          left: entry.color == null ? 0 : -1,
          top: 28,
          child: IgnorePointer(
            child: Container(
              width: entry.color == null ? 7 : 9,
              height: entry.color == null ? 7 : 9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: accent.withValues(alpha: .5),
                    blurRadius: MemoriaGeometry.shadowBlurXs,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(ThemeTokens tokens, String text) {
    return Listener(
      // Dokunmatik uzun basma ile metin seçimi de bir kontrol etkileşimidir:
      // seçim sürüklemesinin gün/yıl kaydırmasına dönüşmemesi için bütün
      // pointer türleri dışlanır.
      onPointerDown: widget.onControlPointerDown,
      child: SelectableText(
        text,
        style: TextStyle(
          color: tokens.entryText,
          fontSize: 15,
          height: 1.6,
          fontWeight: (tokens.id == 'dim' || tokens.id == 'midnight')
              ? FontWeight.w400
              : FontWeight.w500,
          letterSpacing: -0.12,
        ),
      ),
    );
  }
}

/// Vite `DayEntryList` görseli: data URL çözülür, bozuk veri sessizce
/// yer tutucuya düşer (şifreli yedekten gelen eski kayıtlar dahil).
class _EntryImage extends StatelessWidget {
  const _EntryImage({
    required this.data,
    required this.tokens,
    required this.onTap,
    this.sideBySide = false,
  });

  final String data;
  final ThemeTokens tokens;
  final VoidCallback onTap;
  final bool sideBySide;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(sideBySide ? 12 : 14);
    Widget placeholder() => Container(
      height: 72,
      alignment: Alignment.center,
      color: tokens.entryBg,
      child: Icon(
        Icons.broken_image_outlined,
        size: 20,
        color: tokens.secondaryText,
      ),
    );

    final Widget image = JournalPhoto(
      data: data,
      width: double.infinity,
      height: sideBySide ? double.infinity : null,
      thumbnailWidth: sideBySide ? 256 : 768,
      placeholder: (_) => placeholder(),
    );

    return GestureDetector(
      onTap: onTap,
      child: Container(
        key: const Key('entry_image'),
        width: sideBySide ? 80 : double.infinity,
        constraints: BoxConstraints(
          maxHeight: 200,
          minWidth: sideBySide ? 68 : 0,
        ),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: tokens.entryBorder),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: tokens.cardElevation(false).withValues(alpha: 0.55),
              blurRadius: MemoriaGeometry.shadowBlurLg,
              offset: const Offset(0, MemoriaGeometry.shadowOffsetLg),
            ),
          ],
        ),
        child: sideBySide ? AspectRatio(aspectRatio: 1, child: image) : image,
      ),
    );
  }
}

class _NoteRail extends CustomPainter {
  _NoteRail(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (double y = 24; y < size.height; y += 6) {
      canvas.drawLine(
        Offset(3, y),
        Offset(3, (y + 3).clamp(0, size.height).toDouble()),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NoteRail oldDelegate) =>
      oldDelegate.color != color;
}
