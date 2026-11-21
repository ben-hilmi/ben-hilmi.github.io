import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/i18n/v120_copy.dart';
import 'journal_photo.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';

/// Not yazma, fotoğraf ekleme ve geçmişten rastgele bir anı açma alanı.
class ComposerBar extends StatefulWidget {
  const ComposerBar({
    super.key,
    required this.tokens,
    this.onSubmit,
    this.onSave,
    this.onTextChanged,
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
    this.keyboardVisible = false,
    this.editing = false,
    this.onCancelEdit,
    this.dateHint,
    this.topPadding = MemoriaGeometry.composerTopPadding,
  });

  final ThemeTokens tokens;
  final void Function(String text)? onSubmit;
  final Future<bool> Function(String text)? onSave;
  final ValueChanged<String>? onTextChanged;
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
  final bool keyboardVisible;
  final bool editing;
  final VoidCallback? onCancelEdit;
  final String? dateHint;
  final double topPadding;

  @override
  State<ComposerBar> createState() => _ComposerBarState();
}

class _ComposerBarState extends State<ComposerBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  Timer? _diceRollTimer;
  bool _diceRolling = false;
  bool _focused = false;
  bool _saving = false;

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

  Future<void> _submit() async {
    if (_saving) return;
    final String text = _controller.text.trim();
    if (text.isEmpty && widget.image == null) return;
    setState(() => _saving = true);
    try {
      final bool saved;
      if (widget.onSave != null) {
        saved = await widget.onSave!(text);
      } else {
        widget.onSubmit?.call(text);
        saved = widget.onSubmit != null;
      }
      if (!mounted || !saved) return;
      _controller.clear();
      widget.onTextChanged?.call('');
      _focus.unfocus();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Vite `H`: haptic + `handleRandomMemory` + 600ms `dice-rolling`.
  /// Composer metnine dokunulmaz; yazmaya teşvik edici prompt'lar artık
  /// zar düğmesi tarafından kullanılmaz.
  void _rollDice() {
    MemoriaFeedback.dice();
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
    // Tek kompakt eşik kaynağı: 360px altı veya yatay + 520px altı.
    final bool compact = MemoriaGeometry.isCompact(MediaQuery.sizeOf(context));
    final double controlSize = compact
        ? MemoriaGeometry.minimumTouchTarget
        : MemoriaGeometry.composerControl;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final Color bubble = _focused ? t.inputFocusBg : t.inputBubbleBg;
    final Color bubbleBorder = _focused ? t.inputFocusBorder : t.navBorder;

    // Vite `Vi`: padding `3px 12px calc(safe-area-inset-bottom + 7px) 12px`.
    // SafeArea kapatılır; alt inset burada açıkça eklenir ki çift sayılmasın.
    final Widget bar = Padding(
      padding: EdgeInsets.fromLTRB(
        MemoriaGeometry.composerHorizontalPadding,
        widget.topPadding,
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
              color: t.cardBgFocus,
              border: Border.all(color: t.navButtonBorder),
            ),
            child: IconButton(
              key: const Key('composer_dice'),
              tooltip: _strings.randomMemory,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: MemoriaGeometry.minimumTouchTarget,
                minHeight: MemoriaGeometry.minimumTouchTarget,
              ),
              iconSize: 19,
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
                    child: Icon(Icons.casino_outlined, color: t.highlight),
                  ),
                ),
              ),
              onPressed: _saving ? null : _rollDice,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AnimatedContainer(
              duration: motionDuration(
                context,
                const Duration(milliseconds: 160),
              ),
              curve: motionCurve(context, smoothOutCurve),
              padding: const EdgeInsetsDirectional.fromSTEB(16, 1, 5, 1),
              decoration: BoxDecoration(
                color: bubble,
                borderRadius: BorderRadius.circular(
                  MemoriaGeometry.capsuleRadius,
                ),
                border: Border.all(color: bubbleBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: TextField(
                        key: const Key('composer_input'),
                        controller: _controller,
                        readOnly: _saving,
                        minLines: 1,
                        maxLines: widget.keyboardVisible ? 3 : 5,
                        keyboardType: TextInputType.multiline,
                        textInputAction: TextInputAction.newline,
                        onChanged: widget.onTextChanged,
                        focusNode: _focus,
                        style: TextStyle(
                          color: t.entryText,
                          fontSize: 15,
                          height: 1.3,
                        ),
                        cursorColor: t.caret ?? t.highlight,
                        decoration: InputDecoration(
                          hintText: widget.hint ?? _strings.composerHint,
                          hintMaxLines: 1,
                          hintStyle: TextStyle(
                            color: t.inputPlaceholder,
                            fontSize: 14,
                          ),
                          filled: false,
                          // Tema inputDecorationTheme'i enabledBorder/focusedBorder
                          // tanımlıyor; Flutter bunları `border: none` yerine çizer
                          // ve balonun içinde ikinci bir çerçeve oluşur. Tüm
                          // durumlar için açıkça none vererek tek çerçeve bırakılır.
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          focusedErrorBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: MemoriaGeometry.composerAttachmentGap),
                  IconButton(
                    key: const Key('composer_attachment'),
                    tooltip: _strings.attachFile,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: MemoriaGeometry.minimumTouchTarget,
                      height: MemoriaGeometry.minimumTouchTarget,
                    ),
                    iconSize: 19,
                    color: ThemeAccents.accentAlpha(t.id, 0.8),
                    icon: const Icon(Icons.attach_file_rounded),
                    onPressed: _saving ? null : widget.onAttachment,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, child) {
              final bool ready =
                  value.text.trim().isNotEmpty || widget.image != null;
              return _SendButton(
                tokens: t,
                strings: _strings,
                editing: widget.editing,
                saving: _saving,
                onPressed: ready && !_saving ? _submit : null,
              );
            },
          ),
        ],
      ),
    );

    final String? image = widget.image;
    return SafeArea(
      top: false,
      bottom: false,
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (_focused && widget.dateHint != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(68, 0, 68, 6),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.dateHint!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.secondaryText,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ),
              if (widget.editing)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 68),
                  child: Container(
                    padding: const EdgeInsets.only(left: 12),
                    decoration: BoxDecoration(
                      color: t.accentSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: t.entryBorder),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '✏️ ${V120Copy(_strings.language).editNoteHeader}',
                            style: TextStyle(color: t.entryText, fontSize: 12),
                          ),
                        ),
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () {
                                  _controller.clear();
                                  widget.onTextChanged?.call('');
                                  widget.onCancelEdit?.call();
                                  _focus.unfocus();
                                },
                          child: Text(
                            V120Copy(_strings.language).inputCancel,
                            style: TextStyle(color: t.danger, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              AnimatedSwitcher(
                duration: motionDuration(
                  context,
                  MemoriaGeometry.ghostTransition,
                ),
                switchInCurve: motionCurve(context, smoothOutCurve),
                switchOutCurve: motionCurve(context, smoothOutCurve),
                transitionBuilder: (
                  Widget child,
                  Animation<double> animation,
                ) => FadeTransition(opacity: animation, child: child),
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
        ),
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
            child: JournalPhoto(
              data: image,
              key: const Key('composer_image_preview'),
              width: previewSize,
              height: previewSize,
              thumbnailWidth: 160,
              placeholder: (_) => Container(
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
            onPressed: _saving ? null : widget.onClearImage,
          ),
        ],
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.tokens,
    required this.strings,
    required this.editing,
    required this.saving,
    required this.onPressed,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final bool editing;
  final bool saving;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final bool ready = onPressed != null;
    final AccessibleAccentFill accent = ThemeAccents.accessibleAccentFill(
      tokens.id,
    );
    return IconButton(
      key: const Key('composer_send'),
      tooltip: strings.send,
      constraints: const BoxConstraints.tightFor(
        width: MemoriaGeometry.minimumTouchTarget,
        height: MemoriaGeometry.minimumTouchTarget,
      ),
      padding: EdgeInsets.zero,
      iconSize: 18,
      onPressed: onPressed,
      icon: AnimatedContainer(
        duration: motionDuration(context, const Duration(milliseconds: 160)),
        width: MemoriaGeometry.minimumTouchTarget,
        height: MemoriaGeometry.minimumTouchTarget,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ready ? accent.start : tokens.cardBgFocus,
          shape: BoxShape.circle,
          border: Border.all(
            color: ready ? accent.start : tokens.navButtonBorder,
          ),
        ),
        child: saving
            ? SizedBox.square(
                dimension: 15,
                child: CircularProgressIndicator(
                  color: tokens.secondaryText,
                  strokeWidth: 2,
                ),
              )
            : Icon(
                editing ? Icons.check_rounded : Icons.send_rounded,
                color: ready ? accent.color : tokens.secondaryText,
              ),
      ),
    );
  }
}
