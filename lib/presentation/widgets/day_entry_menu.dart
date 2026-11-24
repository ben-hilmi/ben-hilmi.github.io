import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/constants/entry_accents.dart';
import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/motion.dart';
import '../../data/models/journal_entry.dart';

/// Vite `DayEntryMenu.jsx` karşılığı: not kartının sağ üstündeki "..." menüsü.
///
/// - Genişlik [MemoriaGeometry.entryMenuWidth]
/// - Renk seçenekleri: `default` + `EntryAccent.all` (kartla aynı 5 kimlik)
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
  final ModalRoute<dynamic>? ownerRoute = ModalRoute.of(context);
  final MediaQueryData mq = MediaQuery.of(context);
  final double screenW = mq.size.width;
  final double screenH = mq.size.height;

  const double menuWidth = MemoriaGeometry.entryMenuWidth;
  const double estimatedHeight = MemoriaGeometry.entryMenuRowHeight * 7 + 24;
  final double maxRight = screenW > menuWidth + 28 ? screenW - menuWidth : 14;
  final double right = (screenW - buttonRect.right).clamp(14, maxRight);
  final bool openUpward =
      (screenH - buttonRect.bottom) < estimatedHeight &&
      buttonRect.top > (screenH - buttonRect.bottom);
  final double top = openUpward ? 0 : buttonRect.bottom + 4;
  final double bottom = openUpward ? screenH - buttonRect.top + 4 : 0;

  late final OverlayEntry barrierEntry;
  late final OverlayEntry menuEntry;
  bool closed = false;

  // Overlay girdileri rota katmanına değil doğrudan Overlay'e eklenir; rota
  // kapatılırsa Navigator bunları otomatik kaldırmaz. Rota animasyonunu izleyip
  // pop sırasında menüyü kapatarak yığında asılı kalmasını engelleriz.
  AnimationStatusListener? routeListener;

  void close() {
    if (closed) return;
    closed = true;
    final AnimationStatusListener? listener = routeListener;
    if (listener != null) ownerRoute?.animation?.removeStatusListener(listener);
    if (menuEntry.mounted) menuEntry.remove();
    if (barrierEntry.mounted) barrierEntry.remove();
  }

  routeListener = (AnimationStatus status) {
    if (status == AnimationStatus.dismissed ||
        status == AnimationStatus.completed) {
      close();
    }
  };

  barrierEntry = OverlayEntry(
    builder: (BuildContext context) => Positioned.fill(
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: close),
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
  final AnimationStatusListener listener = routeListener;
  ownerRoute?.animation?.addStatusListener(listener);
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

  @override
  Widget build(BuildContext context) {
    // Overlay girişleri Scaffold'un `Material`'ının üstünde yer alır; bu
    // yüzden `InkWell`/`Text` için şeffaf bir `Material` kabuğu gerekir.
    const double radius = MemoriaGeometry.modalRadiusCompact * .7;
    return Material(
      type: MaterialType.transparency,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: motionDuration(context, MemoriaGeometry.modalIn),
        curve: motionCurve(context, smoothOutCurve),
        builder: (BuildContext context, double value, Widget? child) =>
            Opacity(opacity: value, child: child),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: tokens.modalBlur,
              sigmaY: tokens.modalBlur,
            ),
            child: Container(
              width: MemoriaGeometry.entryMenuWidth,
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
              decoration: BoxDecoration(
                color: tokens.modalBg,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: tokens.accentBorder),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: tokens.extras.modalShadow,
                    blurRadius: MemoriaGeometry.modalRadius * 1.25,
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
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 4, 2),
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
          Semantics(
            button: true,
            label: strings.close,
            child: InkWell(
              key: const Key('entry_menu_close'),
              borderRadius: BorderRadius.circular(
                MemoriaGeometry.navButton / 2,
              ),
              onTap: onClose,
              child: SizedBox(
                width: MemoriaGeometry.modalCloseHit,
                height: MemoriaGeometry.modalCloseHit,
                child: Center(
                  child: Icon(
                    Icons.close_rounded,
                    size: MemoriaGeometry.navIconCompact,
                    color: tokens.entryTime,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _colorRow() {
    final Color defaultDot = tokens.navBorder;
    final String? current = entry.color;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: tokens.extras.cardHeaderBorder),
        ),
      ),
      // 3'erli iki satır: her renk 44×44 dokunma hücresine sahip olur.
      // `rail` tonu kart başlığındaki kimlikle birebir aynıdır; `surface`
      // yalnızca dolgu rengi olarak kullanılır (bkz. EntryAccent.background).
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        runAlignment: WrapAlignment.center,
        children: <Widget>[
          _colorDot(
            key: const Key('entry_color_default'),
            color: defaultDot,
            active: current == null || current == 'default',
            label: strings.cardColor,
            onTap: () => onColorSelected(null),
          ),
          for (final EntryAccent accent in EntryAccent.all)
            _colorDot(
              key: Key('entry_color_${accent.id}'),
              color: accent.rail,
              active: current == accent.id,
              label: strings.colorLabel(accent.id),
              onTap: () => onColorSelected(accent.id),
            ),
        ],
      ),
    );
  }

  Widget _colorDot({
    required Key key,
    required Color color,
    required bool active,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: MemoriaGeometry.minimumTouchTarget,
          height: MemoriaGeometry.minimumTouchTarget,
          child: Center(
            child: Container(
              width: MemoriaGeometry.entryMenuDot,
              height: MemoriaGeometry.entryMenuDot,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: active
                    ? Border.all(
                        color: ThemeAccents.accessibleAccentFill(tokens.id)
                            .color,
                        width: 2,
                      )
                    : null,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: tokens.cardShadowFocus.withValues(
                      alpha: active ? 0.55 : 0.3,
                    ),
                    blurRadius: active ? 8 : 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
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
    return SizedBox(
      height: MemoriaGeometry.entryMenuRowHeight,
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(
            MemoriaGeometry.modalRadiusCompact * .4,
          ),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              children: <Widget>[
                Icon(icon, size: MemoriaGeometry.navIconCompact, color: color),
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
        ),
      ),
    );
  }
}
