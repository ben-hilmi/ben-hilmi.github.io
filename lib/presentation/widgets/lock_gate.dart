import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../blocs/lock/lock_bloc.dart';
import '../blocs/lock/lock_event.dart';
import '../blocs/lock/lock_state.dart' as lock;
import '../blocs/lock/lock_mode.dart';
import '../blocs/theme/theme_bloc.dart';
import 'lock_gate_status.dart';
import 'lock_screen.dart';

/// Arka plan / kilit durumunu izler; kilitliyse PIN ekranını gösterir.
class LockGate extends StatefulWidget {
  const LockGate({
    super.key,
    required this.child,
    this.language = 'tr',
    this.onRestoreBackup,
    this.navigatorKey,
  });

  final Widget child;
  final String language;
  final Future<bool> Function(BuildContext context)? onRestoreBackup;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool _obscured = false;
  int _resumeGeneration = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    ++_resumeGeneration;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final LockBloc bloc = context.read<LockBloc>();
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        ++_resumeGeneration;
        setState(() => _obscured = true);
        bloc.add(const LockAppBackgrounded());
      case AppLifecycleState.resumed:
        final int generation = ++_resumeGeneration;
        final Completer<void> completion = Completer<void>();
        bloc.add(LockAppResumed(completion: completion));
        unawaited(
          completion.future.then((_) {
            if (mounted && generation == _resumeGeneration) {
              setState(() => _obscured = false);
            }
          }),
        );
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LockBloc, lock.LockState>(
      builder: (BuildContext context, lock.LockState state) {
        // Başlatma tamamlanmadan özel içeriği asla gösterme; ancak kesin
        // bir kilit modu yokken PIN de isteme.
        final bool pinRequired =
            state.status == lock.LockStatus.locked ||
            (state.status == lock.LockStatus.unlocked &&
                _obscured &&
                state.mode != LockMode.off);
        final Widget? overlay = switch (state.status) {
          lock.LockStatus.initFailed => LockGateStatus.failed(
            key: const ValueKey<String>('lock_gate_init_failed'),
            tokens: context.watch<ThemeBloc>().state.tokens,
            language: widget.language,
            error: state.error,
            onRetry: () => context.read<LockBloc>().add(const LockAppStarted()),
          ),
          lock.LockStatus.unknown => LockGateStatus.checking(
            key: const ValueKey<String>('lock_gate_checking'),
            tokens: context.watch<ThemeBloc>().state.tokens,
            language: widget.language,
          ),
          _ =>
            pinRequired
                ? LockScreen(
                    key: const ValueKey<String>('lock_gate_locked'),
                    tokens: context.watch<ThemeBloc>().state.tokens,
                    language: widget.language,
                    onRestoreBackup: widget.onRestoreBackup,
                    navigatorKey: widget.navigatorKey,
                  )
                : null,
        };
        final bool hidden = overlay != null;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Offstage(
              offstage: hidden,
              child: ExcludeFocus(
                excluding: hidden,
                child: TickerMode(enabled: !hidden, child: widget.child),
              ),
            ),
            if (overlay != null) Positioned.fill(child: overlay),
          ],
        );
      },
    );
  }
}
