import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../blocs/lock/lock_bloc.dart';
import '../blocs/lock/lock_event.dart';
import '../blocs/lock/lock_state.dart' as lock;

/// PIN / biyometri kilit ekranı. Arka plandan dönüşte BLoC tetikler.
class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.tokens,
    this.language = 'tr',
  });

  final ThemeTokens tokens;
  final String language;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final ValueNotifier<String> _pin = ValueNotifier<String>('');

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _key(String digit) {
    if (_pin.value.length >= 8) return;
    _pin.value = '${_pin.value}$digit';
  }

  void _backspace() {
    if (_pin.value.isEmpty) return;
    _pin.value = _pin.value.substring(0, _pin.value.length - 1);
  }

  void _submit() {
    if (_pin.value.isEmpty) return;
    context.read<LockBloc>().add(LockPinSubmitted(_pin.value));
    _pin.value = '';
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    final AppStrings s = AppStrings(widget.language);
    return Scaffold(
      backgroundColor: t.appBg,
      body: SafeArea(
        child: BlocConsumer<LockBloc, lock.LockState>(
          listener: (BuildContext context, lock.LockState state) {
            if (state.status == lock.LockStatus.unlocked) _pin.value = '';
          },
          builder: (BuildContext context, lock.LockState state) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.lock_outline, size: 56, color: t.highlight),
                    const SizedBox(height: 16),
                    Text(
                      s.lockedTitle,
                      style: TextStyle(color: t.dateText, fontSize: 22),
                    ),
                    const SizedBox(height: 24),
                    ValueListenableBuilder<String>(
                      valueListenable: _pin,
                      builder: (_, String pin, __) => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          // Girilen kadar nokta dolu; kalanlar boş halka.
                          // `clamp(4, ...)` kullanmak 0 rakamdayken 4 dolu
                          // nokta gösteriyordu — bu yüzden doluluk ayrık.
                          for (int i = 0;
                              i < (pin.length < 4 ? 4 : pin.length);
                              i++)
                            Container(
                              width: 14,
                              height: 14,
                              margin: const EdgeInsets.symmetric(horizontal: 5),
                              decoration: BoxDecoration(
                                color: i < pin.length
                                    ? t.highlight
                                    : Colors.transparent,
                                shape: BoxShape.circle,
                                border: i < pin.length
                                    ? null
                                    : Border.all(
                                        color: t.navBorder,
                                        width: 1.2,
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (state.error != null)
                      Text(
                        state.error!,
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    if (state.remainingLockout != null)
                      Text(
                        s.retryIn(state.remainingLockout!.inSeconds),
                        style: TextStyle(color: t.secondaryText, fontSize: 13),
                      ),
                    const SizedBox(height: 24),
                    _Keypad(
                      tokens: t,
                      strings: s,
                      biometrics: state.biometricsAvailable,
                      onDigit: _key,
                      onBackspace: _backspace,
                      onSubmit: _submit,
                      onBiometric: () => context
                          .read<LockBloc>()
                          .add(const LockBiometricRequested()),
                    ),
                  ],
                ),
              ),
            );
          },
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
    return Column(
      children: <Widget>[
        for (final List<Widget> row in <List<Widget>>[
          <Widget>[
            _Key(label: '1', tokens: tokens, onTap: () => onDigit('1')),
            _Key(label: '2', tokens: tokens, onTap: () => onDigit('2')),
            _Key(label: '3', tokens: tokens, onTap: () => onDigit('3')),
          ],
          <Widget>[
            _Key(label: '4', tokens: tokens, onTap: () => onDigit('4')),
            _Key(label: '5', tokens: tokens, onTap: () => onDigit('5')),
            _Key(label: '6', tokens: tokens, onTap: () => onDigit('6')),
          ],
          <Widget>[
            _Key(label: '7', tokens: tokens, onTap: () => onDigit('7')),
            _Key(label: '8', tokens: tokens, onTap: () => onDigit('8')),
            _Key(label: '9', tokens: tokens, onTap: () => onDigit('9')),
          ],
          <Widget>[
            if (biometrics)
              _Key(
                label: '☺',
                tokens: tokens,
                onTap: onBiometric,
                tooltip: strings.biometric,
              )
            else
              const SizedBox(width: 72, height: 72),
            _Key(label: '0', tokens: tokens, onTap: () => onDigit('0')),
            _Key(
              label: '⌫',
              tokens: tokens,
              onTap: onBackspace,
              tooltip: strings.deleteKey,
            ),
          ],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: row,
          ),
        const SizedBox(height: 12),
        ElevatedButton(
          key: const Key('lock_unlock'),
          onPressed: onSubmit,
          style: ElevatedButton.styleFrom(
            backgroundColor: tokens.highlight,
            foregroundColor: tokens.isDark ? Colors.black : Colors.white,
          ),
          child: Text(strings.unlock),
        ),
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
  });

  final String label;
  final ThemeTokens tokens;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Container(
        width: 72,
        height: 72,
        margin: const EdgeInsets.all(6),
        child: Semantics(
          label: tooltip ?? label,
          child: InkWell(
            key: Key('lock_key_$label'),
            borderRadius: BorderRadius.circular(36),
            onTap: onTap,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tokens.cardBg,
                shape: BoxShape.circle,
                border: Border.all(color: tokens.navBorder),
              ),
              child: Text(
                label,
                style: TextStyle(color: tokens.dateText, fontSize: 22),
              ),
            ),
          ),
        ),
      );
}
