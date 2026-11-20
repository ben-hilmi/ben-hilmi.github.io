import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../domain/repositories/theme_repository.dart';
import 'theme_event.dart';
import 'theme_state.dart';

class ThemeBloc extends Bloc<ThemeEvent, ThemeState> {
  ThemeBloc({
    required this.repository,
    String language = 'tr',
  })  : _strings = AppStrings(language),
        super(ThemeState(tokens: repository.current)) {
    on<ThemeStarted>(_onStarted);
    on<ThemeSelected>(_onSelected);
    on<ThemeRewardGranted>(_onRewardGranted);
  }

  final ThemeRepository repository;
  final AppStrings _strings;

  Set<String> _unlockedIds() => <String>{
        for (final String id in AppConstants.themeIds)
          if (repository.isUnlocked(id)) id,
      };

  Future<void> _onStarted(ThemeStarted event, Emitter<ThemeState> emit) async {
    await for (final tokens in repository.watchSelected()) {
      emit(ThemeState(tokens: tokens, unlocked: _unlockedIds()));
    }
  }

  Future<void> _onSelected(
      ThemeSelected event, Emitter<ThemeState> emit) async {
    try {
      await repository.select(event.id);
    } on StateError {
      emit(state.copyWith(message: _strings.themeLockedMessage));
    }
  }

  Future<void> _onRewardGranted(
    ThemeRewardGranted event,
    Emitter<ThemeState> emit,
  ) async {
    await repository.grantRewardedAccess(event.id);
    emit(state.copyWith(
      unlocked: _unlockedIds(),
      message: _strings.rewardGranted,
    ));
  }
}
