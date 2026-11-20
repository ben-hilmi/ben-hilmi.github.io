import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';

/// Alt metin ekleme çubuğu:
/// - Sol tarafta dairesel Zar (Dice) butonu (rastgele anıya atlar)
/// - Ortada metin alanı ve Ataş ikonu
/// - Sağ tarafta dairesel Gönder (Send) ikonu
///
/// Ölçüler yayınlanan AAB CSS'inden alınmıştır: 48×48 butonlar, ≤600px'de
/// 42×42. Tüm kullanıcı metinleri 7 dilde yerelleştirilmiştir.
class ComposerBar extends StatefulWidget {
  const ComposerBar({
    super.key,
    required this.tokens,
    required this.onSubmit,
    this.hint,
    this.strings,
    this.onFocusChanged,
    this.onAttachment,
    this.onRandomMemory,
    this.image,
    this.onClearImage,
    this.editToken = 0,
    this.editText,
    this.autoFocus = true,
  });

  final ThemeTokens tokens;
  final void Function(String text) onSubmit;
  final String? hint;
  final AppStrings? strings;
  final void Function(bool focused)? onFocusChanged;
  final VoidCallback? onAttachment;

  /// Vite `InputBar.handleRandomMemory`: zar animasyonu çağrıyla birlikte
  /// oynar; rastgele not seçimi ve tarihe atlama ana ekrandadır.
  final VoidCallback? onRandomMemory;

  /// Vite `selectedImage`: gönderim öncesi bekletilen data URL.
  final String? image;
  final VoidCallback? onClearImage;

  /// Vite `startEdit`: her artışta composer `editText` ile doldurulur ve
  /// odaklanır (aynı notun tekrar düzenlenmesi dahil).
  final int editToken;
  final String? editText;

  /// Vite `closeOnboarding`: rehber kapanışı ipucunu oynatacaksa composer
  /// doldurulsa bile odaklanmaz; aksi hâlde 120 ms sonra odaklanır.
  final bool autoFocus;

  @override
  State<ComposerBar> createState() => _ComposerBarState();
}

class _ComposerBarState extends State<ComposerBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  Timer? _diceRollTimer;
  bool _diceRolling = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus == _focused) return;
      _focused = _focus.hasFocus;
      setState(() {});
      widget.onFocusChanged?.call(_focused);
    });
  }

  @override
  void didUpdateWidget(covariant ComposerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.editToken != oldWidget.editToken && widget.editToken > 0) {
      _controller.text = widget.editText ?? '';
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: _controller.text.length),
      );
      if (widget.autoFocus) _focus.requestFocus();
    }
  }

  @override
  void dispose() {
    _diceRollTimer?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  AppStrings get _strings => widget.strings ?? AppStrings.tr;

  void _submit() {
    final String text = _controller.text.trim();
    if (text.isEmpty && widget.image == null) return;
    widget.onSubmit(text);
    _controller.clear();
    // Vite `addEntry` başarı sonrası `inputRef.current.blur()` + `setIsFocused(false)`.
    _focus.unfocus();
  }

  /// Vite `H`: haptic + `handleRandomMemory` + 600ms `dice-rolling`.
  /// Composer metnine dokunulmaz; yazmaya teşvik edici prompt'lar artık
  /// zar düğmesi tarafından kullanılmaz.
  void _rollDice() {
    MemoriaFeedback.selection();
    widget.onRandomMemory?.call();
    if (!mounted) return;
    setState(() => _diceRolling = true);
    _diceRollTimer?.cancel();
    _diceRollTimer = Timer(MemoriaGeometry.diceRoll, () {
      if (!mounted) return;
      setState(() => _diceRolling = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    final bool compact = MediaQuery.sizeOf(context).width <= 600;
    final double controlSize = compact
        ? MemoriaGeometry.composerControlCompact
        : MemoriaGeometry.composerControl;
    // Kompakt kapsül 42px olsa da ataş düğmesinin 44×44 dokunma alanını
    // sığdırmak için yükseklik minimum hedefe yükseltilir.
    final double capsuleHeight = compact
        ? MemoriaGeometry.minimumTouchTarget
        : MemoriaGeometry.capsuleMinHeight;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final Color bubble = _focused ? t.inputFocusBg : t.inputBubbleBg;
    final Color bubbleBorder = _focused ? t.inputFocusBorder : t.navBorder;

    // Vite `Vi`: padding `3px 12px calc(safe-area-inset-bottom + 7px) 12px`.
    // SafeArea kapatılır; alt inset burada açıkça eklenir ki çift sayılmasın.
    final Widget bar = Padding(
      padding: EdgeInsets.fromLTRB(
        MemoriaGeometry.composerHorizontalPadding,
        MemoriaGeometry.composerTopPadding,
        MemoriaGeometry.composerHorizontalPadding,
        bottomInset + MemoriaGeometry.composerBottomGap,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Container(
            width: controlSize,
            height: controlSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: t.navButtonBorder, width: 1),
              color: t.cardBgFocus,
            ),
            child: IconButton(
              key: const Key('composer_dice'),
              tooltip: _strings.randomMemory,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: MemoriaGeometry.minimumTouchTarget,
                minHeight: MemoriaGeometry.minimumTouchTarget,
              ),
              iconSize: 22,
              icon: Semantics(
                excludeSemantics: true,
                child: AnimatedRotation(
                  turns: _diceRolling ? 1 : 0,
                  duration: motionDuration(context, MemoriaGeometry.diceRoll),
                  curve: motionCurve(context, cardSpringCurve),
                  child: AnimatedScale(
                    scale: _diceRolling ? 1.2 : 1,
                    duration: motionDuration(context, MemoriaGeometry.diceRoll),
                    curve: motionCurve(context, cardSpringCurve),
                    child: Icon(Icons.casino_outlined, color: t.foreground),
                  ),
                ),
              ),
              onPressed: _rollDice,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: capsuleHeight,
              // Vite `.composer-capsule`: `1px 14px 1px 18px`.
              padding: const EdgeInsets.only(
                left: MemoriaGeometry.capsuleLeadingPadding,
                right: MemoriaGeometry.capsuleTrailingPadding,
              ),
              decoration: BoxDecoration(
                color: bubble,
                borderRadius:
                    BorderRadius.circular(MemoriaGeometry.capsuleRadius),
                border: Border.all(color: bubbleBorder, width: 1.0),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: t.cardShadow.withOpacity(0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('composer_input'),
                      controller: _controller,
                      focusNode: _focus,
                      style: TextStyle(color: t.entryText, fontSize: 15),
                      cursorColor: t.caret ?? t.highlight,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        hintText: widget.hint ?? _strings.composerHint,
                        hintStyle: TextStyle(
                          color: t.inputPlaceholder,
                          fontSize: 14,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  // Vite `Bi` iç satırı: `gap:6`.
                  const SizedBox(width: MemoriaGeometry.composerAttachmentGap),
                  IconButton(
                    key: const Key('composer_attachment'),
                    tooltip: _strings.attachFile,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: MemoriaGeometry.minimumTouchTarget,
                      minHeight: MemoriaGeometry.minimumTouchTarget,
                    ),
                    iconSize: 20,
                    icon: Icon(
                      Icons.attach_file_rounded,
                      color: ThemeAccents.accentAlpha(t.id, 0.8),
                    ),
                    onPressed: widget.onAttachment,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _SendButton(
            tokens: t,
            strings: _strings,
            size: controlSize,
            onPressed: _submit,
          ),
        ],
      ),
    );

    final String? image = widget.image;
    return SafeArea(
      top: false,
      bottom: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AnimatedSwitcher(
            duration: motionDuration(context, MemoriaGeometry.ghostTransition),
            switchInCurve: motionCurve(context, smoothOutCurve),
            switchOutCurve: motionCurve(context, smoothOutCurve),
            transitionBuilder: (Widget child, Animation<double> animation) =>
                FadeTransition(opacity: animation, child: child),
            child: image == null
                ? const SizedBox.shrink(key: ValueKey<String>('no_image'))
                : KeyedSubtree(
                    key: ValueKey<String>(image),
                    child: _imagePreview(t, image),
                  ),
          ),
          bar,
        ],
      ),
    );
  }

  Widget _imagePreview(ThemeTokens t, String image) {
    const double previewSize = MemoriaGeometry.minimumTouchTarget;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MemoriaGeometry.composerHorizontalPadding,
        6,
        MemoriaGeometry.composerHorizontalPadding,
        0,
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(
              MemoriaGeometry.modalRadiusCompact * .5,
            ),
            child: Image.memory(
              _decodeDataUrl(image),
              key: const Key('composer_image_preview'),
              width: previewSize,
              height: previewSize,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: previewSize,
                height: previewSize,
                color: t.entryBg,
                child: Icon(
                  Icons.broken_image_outlined,
                  size: 18,
                  color: t.secondaryText,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _strings.photoAttached,
              style: TextStyle(color: t.secondaryText, fontSize: 12),
            ),
          ),
          IconButton(
            key: const Key('composer_image_clear'),
            tooltip: _strings.deleteEntry,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: MemoriaGeometry.minimumTouchTarget,
              minHeight: MemoriaGeometry.minimumTouchTarget,
            ),
            iconSize: 18,
            icon: Icon(Icons.close_rounded, color: t.secondaryText),
            onPressed: widget.onClearImage,
          ),
        ],
      ),
    );
  }

  static Uint8List _decodeDataUrl(String value) {
    final int comma = value.indexOf(',');
    if (value.startsWith('data:') && comma >= 0) {
      return base64Decode(value.substring(comma + 1));
    }
    return base64Decode(value);
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.tokens,
    required this.strings,
    required this.size,
    required this.onPressed,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final List<Color>? gradient = tokens.sendBgGradient;
    final bool lightSurface =
        tokens.id == 'light' || tokens.id == 'glass' || tokens.id == 'blossom';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        // Vite `auxiliaryButtonThemes.js: sendBackground` — light/glass/blossom
        // kontrast bazlı sabit dolgu kullanır, diğer temalarda gradient korunur.
        gradient: lightSurface || gradient == null
            ? null
            : LinearGradient(
                colors: gradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
        color: lightSurface
            ? tokens.sendSurface
            : (gradient == null ? tokens.sendBg : null),
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: tokens.extras.sendShadow,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: IconButton(
        key: const Key('composer_send'),
        tooltip: strings.send,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(
          minWidth: MemoriaGeometry.minimumTouchTarget,
          minHeight: MemoriaGeometry.minimumTouchTarget,
        ),
        iconSize: 20,
        // Vite `textOnAccent`: okunabilirlik yüzeyin parlaklığına göre seçilir.
        color: lightSurface
            ? ThemeAccents.accessibleAccentFill(tokens.id).color
            : const Color(0xFFFFFFFF),
        icon: const Icon(Icons.send_rounded),
        onPressed: onPressed,
      ),
    );
  }
}
