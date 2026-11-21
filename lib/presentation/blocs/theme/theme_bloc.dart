import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/i18n/app_strings.dart';
import '../../../domain/repositories/theme_repository.dart';
import 'theme_event.dart';
import 'theme_state.dart';

class ThemeBloc extends Bloc<ThemeEvent, ThemeState> {
  ThemeBloc({required this.repository, String language = 'tr'})
    : _strings = AppStrings(language),
      super(ThemeState(tokens: repository.current)) {
    on<ThemeStarted>(_onStarted);
    on<ThemeLanguageChanged>(_onLanguageChanged);
    on<ThemeSelected>(_onSelected);
    on<ThemeRewardGranted>(_onRewardGranted);
  }

  final ThemeRepository repository;
  AppStrings _strings;

  Set<String> _unlockedIds() => <String>{
    for (final String id in AppConstants.themeIds)
      if (repository.isUnlocked(id)) id,
  };

  void _onLanguageChanged(
    ThemeLanguageChanged event,
    Emitter<ThemeState> emit,
  ) {
    _strings = AppStrings(event.language);
  }

  Future<void> _onStarted(ThemeStarted event, Emitter<ThemeState> emit) async {
    await emit.forEach(
      repository.watchSelected(),
      onData: (tokens) => ThemeState(tokens: tokens, unlocked: _unlockedIds()),
    );
  }

  Future<void> _onSelected(
    ThemeSelected event,
    Emitter<ThemeState> emit,
  ) async {
    if (!repository.isUnlocked(event.id)) {
      if (!isClosed) {
        emit(state.copyWith(message: _strings.themeLockedMessage));
      }
      return;
    }
    try {
      await repository.select(event.id);
    } on Object {
      if (!isClosed) {
        emit(state.copyWith(message: _strings.saveError));
      }
    }
  }

  Future<void> _onRewardGranted(
    ThemeRewardGranted event,
    Emitter<ThemeState> emit,
  ) async {
    try {
      await repository.grantRewardedAccess(event.id);
      await repository.select(event.id);
      if (!isClosed) {
        emit(
          state.copyWith(
            unlocked: _unlockedIds(),
            message: _strings.rewardGranted,
          ),
        );
      }
    } on Object {
      if (!isClosed) {
        emit(state.copyWith(message: _strings.saveError));
      }
    }
  }
}
