import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../modals/app_dialog.dart';
import '../blocs/lock/lock_bloc.dart';
import '../blocs/lock/lock_event.dart';
import '../blocs/lock/lock_state.dart' as lock;

/// PIN / biyometri kilit ekranı. Arka plandan dönüşte BLoC tetikler.
class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.tokens,
    this.language = 'tr',
    this.onRestoreBackup,
    this.navigatorKey,
  });

  final ThemeTokens tokens;
  final String language;
  final GlobalKey<NavigatorState>? navigatorKey;

  /// PIN kurtarma dialogundaki "Yedekten geri yükle" eylemi.
  ///
  /// Başarılı geri yükleme sonrası PIN kaldırılır; çağıran bu sözleşmeyi
  /// yerine getirir. Sahte dosya servisi enjekte etmek için testler de
  /// geçersiz kılabilir.
  final Future<bool> Function(BuildContext context)? onRestoreBackup;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<String> _pin = ValueNotifier<String>('');
  late final AnimationController _shakeController;
  String? _lastError;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: MemoriaGeometry.pinShake,
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _triggerShake() {
    final Duration duration = motionDuration(context, MemoriaGeometry.pinShake);
    if (duration == Duration.zero) return;
    _shakeController.duration = duration;
    _shakeController.forward(from: 0);
  }

  void _key(String digit) {
    MemoriaFeedback.kind(FeedbackKind.nav);
    if (_pin.value.length >= 8) return;
    _pin.value = '${_pin.value}$digit';
    // 4–8 hane tamamlandığında otomatik doğrula; ayrı Unlock dokunması
    // gereksiz bir adımdı. Kullanıcı 4 hane girince hemen açılır.
    if (_pin.value.length >= 4) _submit();
  }

  void _backspace() {
    MemoriaFeedback.kind(FeedbackKind.tap);
    if (_pin.value.isEmpty) return;
    _pin.value = _pin.value.substring(0, _pin.value.length - 1);
  }

  void _submit() {
    if (_pin.value.isEmpty) return;
    MemoriaFeedback.kind(FeedbackKind.commit);
    context.read<LockBloc>().add(LockPinSubmitted(_pin.value));
    _pin.value = '';
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    final ThemeExtras extras = t.extras;
    final AppStrings s = AppStrings(widget.language);
    final AccessibleAccentFill accent = ThemeAccents.accessibleAccentFill(t.id);
    return Scaffold(
      backgroundColor: t.appBg,
      body: PopScope(
        canPop: false,
        child: SafeArea(
          child: BlocConsumer<LockBloc, lock.LockState>(
            listener: (BuildContext context, lock.LockState state) {
              if (state.status == lock.LockStatus.unlocked) _pin.value = '';
              if (state.error != null && state.error != _lastError) {
                MemoriaFeedback.kind(FeedbackKind.destructive);
                _triggerShake();
              }
              _lastError = state.error;
            },
            builder: (BuildContext context, lock.LockState state) {
              final Duration messageDuration = motionDuration(
                context,
                MemoriaGeometry.ghostTransition,
              );
              final Curve messageCurve = motionCurve(context, smoothOutCurve);
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(MemoriaGeometry.modalPadding),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: MemoriaGeometry.pinCardMaxWidth,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.auto_stories_rounded,
                          size: 18,
                          color: t.secondaryText.withValues(alpha: .7),
                        ),
                        const SizedBox(height: 10),
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 52,
                          color: t.highlight,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          s.lockedTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: extras.modalText,
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.01,
                          ),
                        ),
                        const SizedBox(height: 22),
                        AnimatedBuilder(
                          animation: _shakeController,
                          builder: (BuildContext context, Widget? child) {
                            final double tValue = _shakeController.value;
                            final double offset = tValue == 0
                                ? 0
                                : math.sin(tValue * math.pi * 8) *
                                      (1 - tValue) *
                                      10;
                            return Transform.translate(
                              offset: Offset(offset, 0),
                              child: child,
                            );
                          },
                          child: ValueListenableBuilder<String>(
                            valueListenable: _pin,
                            builder: (_, String pin, _) => Semantics(
                              label: s.lockedTitle,
                              value: '${pin.length}',
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  // Girilen kadar nokta dolu; kalanlar boş halka.
                                  // `clamp(4, ...)` kullanmak 0 rakamdayken 4 dolu
                                  // nokta gösteriyordu — bu yüzden doluluk ayrık.
                                  for (
                                    int i = 0;
                                    i < (pin.length < 4 ? 4 : pin.length);
                                    i++
                                  )
                                    AnimatedContainer(
                                      duration: messageDuration,
                                      curve: messageCurve,
                                      width: MemoriaGeometry.pinDot,
                                      height: MemoriaGeometry.pinDot,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: i < pin.length
                                            ? t.highlight
                                            : Colors.transparent,
                                        shape: BoxShape.circle,
                                        border: i < pin.length
                                            ? null
                                            : Border.all(
                                                color: t.navBorder,
                                                width: MemoriaGeometry
                                                    .pinDotBorder,
                                              ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: messageDuration,
                          switchInCurve: messageCurve,
                          switchOutCurve: messageCurve,
                          child: state.error != null
                              ? Padding(
                                  key: ValueKey<String>(
                                    'lock_error_${state.error}',
                                  ),
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    state.error!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: t.danger,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(
                                  key: ValueKey<String>('lock_error_empty'),
                                ),
                        ),
                        AnimatedSwitcher(
                          duration: messageDuration,
                          switchInCurve: messageCurve,
                          switchOutCurve: messageCurve,
                          child: state.remainingLockout != null
                              ? Padding(
                                  key: ValueKey<int>(
                                    state.remainingLockout!.inSeconds,
                                  ),
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    s.retryIn(
                                      state.remainingLockout!.inSeconds,
                                    ),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: extras.modalSubtext,
                                      fontSize: 13,
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(
                                  key: ValueKey<String>('lock_lockout_empty'),
                                ),
                        ),
                        const SizedBox(height: 22),
                        _Keypad(
                          tokens: t,
                          strings: s,
                          biometrics: state.biometricsAvailable,
                          onDigit: _key,
                          onBackspace: _backspace,
                          onSubmit: _submit,
                          onBiometric: () {
                            MemoriaFeedback.kind(FeedbackKind.tap);
                            context.read<LockBloc>().add(
                              const LockBiometricRequested(),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Semantics(
                          button: true,
                          label: s.unlock,
                          child: SizedBox(
                            width: double.infinity,
                            height: MemoriaGeometry.minimumTouchTarget,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  MemoriaGeometry.modalRadiusCompact * .7,
                                ),
                                gradient: LinearGradient(
                                  colors: <Color>[accent.start, accent.end],
                                ),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: const Key('lock_unlock'),
                                  borderRadius: BorderRadius.circular(
                                    MemoriaGeometry.modalRadiusCompact * .7,
                                  ),
                                  onTap: _submit,
                                  child: Center(
                                    child: Text(
                                      s.unlock,
                                      style: TextStyle(
                                        color: accent.color,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          key: const Key('lock_forgot_pin'),
                          onPressed: () {
                            MemoriaFeedback.kind(FeedbackKind.tap);
                            unawaited(
                              showMemoriaDialog<void>(
                                context:
                                    widget
                                        .navigatorKey
                                        ?.currentState
                                        ?.overlay
                                        ?.context ??
                                    context,
                                tokens: t,
                                semanticLabel: s.forgotPinDialogTitle,
                                barrierDismissible: false,
                                builder: (BuildContext ctx) => AlertDialog(
                                  backgroundColor: t.modalBg,
                                  title: Text(
                                    s.forgotPinDialogTitle,
                                    style: TextStyle(color: extras.modalText),
                                  ),
                                  content: Text(
                                    s.forgotPinDialogDesc,
                                    style: TextStyle(
                                      color: extras.modalSubtext,
                                    ),
                                  ),
                                  actions: <Widget>[
                                    TextButton(
                                      key: const Key('lock_forgot_cancel'),
                                      onPressed: () => Navigator.of(ctx).pop(),
                                      child: Text(
                                        s.cancel,
                                        style: TextStyle(
                                          color: t.secondaryText,
                                        ),
                                      ),
                                    ),
                                    if (widget.onRestoreBackup != null)
                                      TextButton(
                                        key: const Key('lock_forgot_restore'),
                                        onPressed: () {
                                          final Future<bool> Function(
                                            BuildContext context,
                                          )
                                          restore = widget.onRestoreBackup!;
                                          Navigator.of(ctx).pop();
                                          unawaited(restore(context));
                                        },
                                        child: Text(
                                          s.restoreFromBackup,
                                          style: TextStyle(color: t.highlight),
                                        ),
                                      ),
                                    if (state.biometricsAvailable)
                                      TextButton(
                                        onPressed: () {
                                          Navigator.of(ctx).pop();
                                          context.read<LockBloc>().add(
                                            const LockBiometricRequested(),
                                          );
                                        },
                                        child: Text(
                                          s.biometricReason,
                                          style: TextStyle(color: t.highlight),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                          child: Text(
                            s.forgotPin,
                            style: TextStyle(
                              color: t.secondaryText,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.tokens,
    required this.strings,
    required this.biometrics,
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
    required this.onBiometric,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final bool biometrics;
  final void Function(String digit) onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;
  final VoidCallback onBiometric;

  @override
  Widget build(BuildContext context) {
    const double gapH = MemoriaGeometry.pinKeypadGapHorizontal;
    const double gapV = MemoriaGeometry.pinKeypadGapVertical;
    const double keySize = MemoriaGeometry.pinKey;

    final List<List<Widget>> rows = <List<Widget>>[
      <Widget>[
        _Key(label: '1', tokens: tokens, onTap: () => onDigit('1')),
        const SizedBox(width: gapH),
        _Key(label: '2', tokens: tokens, onTap: () => onDigit('2')),
        const SizedBox(width: gapH),
        _Key(label: '3', tokens: tokens, onTap: () => onDigit('3')),
      ],
      <Widget>[
        _Key(label: '4', tokens: tokens, onTap: () => onDigit('4')),
        const SizedBox(width: gapH),
        _Key(label: '5', tokens: tokens, onTap: () => onDigit('5')),
        const SizedBox(width: gapH),
        _Key(label: '6', tokens: tokens, onTap: () => onDigit('6')),
      ],
      <Widget>[
        _Key(label: '7', tokens: tokens, onTap: () => onDigit('7')),
        const SizedBox(width: gapH),
        _Key(label: '8', tokens: tokens, onTap: () => onDigit('8')),
        const SizedBox(width: gapH),
        _Key(label: '9', tokens: tokens, onTap: () => onDigit('9')),
      ],
      <Widget>[
        if (biometrics)
          _Key(
            label: 'biometric',
            icon: Icons.fingerprint_rounded,
            tokens: tokens,
            onTap: onBiometric,
            tooltip: strings.biometric,
          )
        else
          const SizedBox(width: keySize, height: keySize),
        const SizedBox(width: gapH),
        _Key(label: '0', tokens: tokens, onTap: () => onDigit('0')),
        const SizedBox(width: gapH),
        _Key(
          label: '⌫',
          icon: Icons.backspace_outlined,
          tokens: tokens,
          onTap: onBackspace,
          tooltip: strings.deleteKey,
        ),
      ],
    ];

    return Column(
      children: <Widget>[
        for (int i = 0; i < rows.length; i++) ...<Widget>[
          Row(mainAxisAlignment: MainAxisAlignment.center, children: rows[i]),
          if (i != rows.length - 1) const SizedBox(height: gapV),
        ],
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.tokens,
    required this.onTap,
    this.tooltip,
    this.icon,
  });

  final String label;
  final ThemeTokens tokens;
  final VoidCallback onTap;
  final String? tooltip;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = tokens;
    const double size = MemoriaGeometry.pinKey;
    return Semantics(
      button: true,
      label: tooltip ?? label,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: t.cardBg,
          shape: CircleBorder(
            side: BorderSide(color: t.navBorder.withValues(alpha: .9)),
          ),
          child: InkWell(
            key: Key('lock_key_$label'),
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Center(
              child: icon != null
                  ? Icon(icon, size: 24, color: t.dateText)
                  : Text(
                      label,
                      style: TextStyle(
                        color: t.dateText,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
