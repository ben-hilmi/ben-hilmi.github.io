import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/utils/motion.dart';
import '../blocs/lock/lock_bloc.dart';
import '../blocs/lock/lock_event.dart';
import '../blocs/lock/lock_state.dart' as lock;
import '../blocs/theme/theme_bloc.dart';
import 'lock_screen.dart';

/// Arka plan / kilit durumunu izler; kilitliyse PIN ekranını gösterir.
class LockGate extends StatefulWidget {
  const LockGate({
    super.key,
    required this.child,
    this.language = 'tr',
  });

  final Widget child;
  final String language;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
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
        bloc.add(const LockAppBackgrounded());
      case AppLifecycleState.resumed:
        bloc.add(const LockAppResumed());
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LockBloc, lock.LockState>(
      builder: (BuildContext context, lock.LockState state) {
        // Başlatma tamamlanmadan (unknown) özel içeriği asla gösterme.
        final bool locked = state.status == lock.LockStatus.locked ||
            state.status == lock.LockStatus.unknown;
        return Semantics(
          container: true,
          child: AnimatedSwitcher(
            duration: motionDuration(context, MemoriaGeometry.cardOpacity),
            switchInCurve: motionCurve(context, smoothOutCurve),
            switchOutCurve: motionCurve(context, smoothOutCurve),
            layoutBuilder:
                (Widget? currentChild, List<Widget> previousChildren) =>
                    currentChild ?? const SizedBox.shrink(),
            transitionBuilder: (Widget child, Animation<double> animation) =>
                FadeTransition(opacity: animation, child: child),
            child: locked
                ? KeyedSubtree(
                    key: const ValueKey<String>('lock_gate_locked'),
                    child: LockScreen(
                      tokens: context.watch<ThemeBloc>().state.tokens,
                      language: widget.language,
                    ),
                  )
                : KeyedSubtree(
                    key: const ValueKey<String>('lock_gate_unlocked'),
                    child: widget.child,
                  ),
          ),
        );
      },
    );
  }
}
