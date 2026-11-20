import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../data/models/journal_entry.dart';

/// Vite `DayEntryMenu.jsx` karşılığı: not kartının sağ üstündeki "..." menüsü.
///
/// - Genişlik `130`, `radius 14`, `padding 6 6 8`
/// - Renk seçenekleri: `default` / `yellow` / `red`
/// - Düzenle / Kopyala / Sil satırları
/// - Dışına dokunma veya kapat düğmesi menüyü kapatır
void showDayEntryMenu({
  required BuildContext context,
  required ThemeTokens tokens,
  required AppStrings strings,
  required JournalEntry entry,
  required Rect buttonRect,
  required ValueChanged<String?> onColorSelected,
  required VoidCallback onEdit,
  required VoidCallback onCopy,
  required VoidCallback onDelete,
}) {
  final OverlayState overlay = Overlay.of(context);
  final MediaQueryData mq = MediaQuery.of(context);
  final double screenW = mq.size.width;
  final double screenH = mq.size.height;

  const double menuWidth = 130;
  const double estimatedHeight = 240;
  final double right =
      (screenW - buttonRect.right).clamp(14, screenW - menuWidth);
  final bool openUpward = (screenH - buttonRect.bottom) < estimatedHeight &&
      buttonRect.top > (screenH - buttonRect.bottom);
  final double top = openUpward ? 0 : buttonRect.bottom + 4;
  final double bottom = openUpward ? screenH - buttonRect.top + 4 : 0;

  late final OverlayEntry barrierEntry;
  late final OverlayEntry menuEntry;
  bool closed = false;
  void close() {
    if (closed) return;
    closed = true;
    if (menuEntry.mounted) menuEntry.remove();
    if (barrierEntry.mounted) barrierEntry.remove();
  }

  barrierEntry = OverlayEntry(
    builder: (BuildContext context) => Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: close,
      ),
    ),
  );

  menuEntry = OverlayEntry(
    builder: (BuildContext context) => Positioned(
      right: right,
      top: openUpward ? null : top,
      bottom: openUpward ? bottom : null,
      child: _EntryMenuRoute(
        label: '${strings.cardColor} · ${strings.edit}',
        onClose: close,
        child: _EntryMenuPanel(
          tokens: tokens,
          strings: strings,
          entry: entry,
          onClose: close,
          onColorSelected: (String? color) {
            close();
            onColorSelected(color);
          },
          onEdit: () {
            close();
            onEdit();
          },
          onCopy: () {
            close();
            onCopy();
          },
          onDelete: () {
            close();
            onDelete();
          },
        ),
      ),
    ),
  );

  overlay.insert(barrierEntry);
  overlay.insert(menuEntry);
}

/// Overlay paneli için küçük odak/erişilebilirlik kabuğu.
///
/// `Positioned` Overlay'ın doğrudan çocuğu kalır; bu widget yalnızca paneli
/// sarar. Escape menüyü kapatır, ekleme anında odak panel alır.
class _EntryMenuRoute extends StatefulWidget {
  const _EntryMenuRoute({
    required this.label,
    required this.onClose,
    required this.child,
  });

  final String label;
  final VoidCallback onClose;
  final Widget child;

  @override
  State<_EntryMenuRoute> createState() => _EntryMenuRouteState();
}

class _EntryMenuRouteState extends State<_EntryMenuRoute> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'entry_menu');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _onKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      namesRoute: true,
      label: widget.label,
      child: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKeyEvent,
        child: widget.child,
      ),
    );
  }
}

class _EntryMenuPanel extends StatelessWidget {
  const _EntryMenuPanel({
    required this.tokens,
    required this.strings,
    required this.entry,
    required this.onClose,
    required this.onColorSelected,
    required this.onEdit,
    required this.onCopy,
    required this.onDelete,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final JournalEntry entry;
  final VoidCallback onClose;
  final ValueChanged<String?> onColorSelected;
  final VoidCallback onEdit;
  final VoidCallback onCopy;
  final VoidCallback onDelete;

  bool get _isLight =>
      tokens.id == 'light' || tokens.id == 'glass' || tokens.id == 'blossom';

  Color get _background => switch (tokens.id) {
        'glass' => const Color(0xFAF9F5EB),
        'light' || 'blossom' => const Color(0xFAFFFFFF),
        'dim' => const Color(0xFA443B5C),
        'sage' => tokens.modalBg,
        _ => const Color(0xFA12101A),
      };

  Color get _border {
    switch (tokens.id) {
      case 'glass':
        return const Color(0xF2FFFCF2);
      case 'light':
        return const Color(0x1F000000);
      case 'blossom':
        return tokens.accentStrong.withOpacity(0.22);
      case 'sage':
        return tokens.accentStrong.withOpacity(0.35);
      default:
        return tokens.accentStrong
            .withOpacity(tokens.id == 'dim' ? 0.28 : 0.30);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Overlay girişleri Scaffold'un `Material`'ının üstünde yer alır; bu
    // yüzden `InkWell`/`Text` için şeffaf bir `Material` kabuğu gerekir.
    return Material(
      type: MaterialType.transparency,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            width: 130,
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _border),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: tokens.id == 'light'
                      ? const Color(0x2E000000)
                      : const Color(0xB3000000),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(),
                _colorRow(),
                _actionRow(
                  key: const Key('entry_menu_edit'),
                  icon: Icons.edit_outlined,
                  label: strings.edit,
                  color: tokens.entryText,
                  onTap: onEdit,
                ),
                _actionRow(
                  key: const Key('entry_menu_copy'),
                  icon: Icons.copy_rounded,
                  label: strings.copy,
                  color: tokens.entryText,
                  onTap: onCopy,
                ),
                _actionRow(
                  key: const Key('entry_menu_delete'),
                  icon: Icons.delete_outline_rounded,
                  label: strings.deleteEntry,
                  color: tokens.danger,
                  onTap: onDelete,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              strings.cardColor.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: tokens.entryTime,
                letterSpacing: 0.5,
              ),
            ),
          ),
          InkWell(
            key: const Key('entry_menu_close'),
            borderRadius: BorderRadius.circular(20),
            onTap: onClose,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                Icons.close_rounded,
                size: 16,
                color: tokens.entryTime,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _colorRow() {
    final Color defaultDot =
        _isLight ? const Color(0x2E000000) : const Color(0x40FFFFFF);
    final String? current = entry.color;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: tokens.extras.cardHeaderBorder),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: <Widget>[
          _colorDot(
            key: const Key('entry_color_default'),
            color: defaultDot,
            active: current == null || current == 'default',
            onTap: () => onColorSelected(null),
          ),
          _colorDot(
            key: const Key('entry_color_yellow'),
            color: const Color(0xFFFFC107),
            active: current == 'yellow',
            onTap: () => onColorSelected('yellow'),
          ),
          _colorDot(
            key: const Key('entry_color_red'),
            color: const Color(0xFFF44336),
            active: current == 'red',
            onTap: () => onColorSelected('red'),
          ),
        ],
      ),
    );
  }

  Widget _colorDot({
    required Key key,
    required Color color,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: active ? Border.all(color: Colors.white, width: 2) : null,
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: active ? const Color(0x80000000) : const Color(0x33000000),
              blurRadius: active ? 8 : 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionRow({
    required Key key,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: color, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
