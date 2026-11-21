import '../../../core/utils/date_utils.dart';
import '../../../data/models/journal_entry.dart';

enum JournalStatus { initial, loading, ready, failure }

class JournalState {
  const JournalState({
    required this.status,
    required this.selectedDateKey,
    this.entries = const <String, List<JournalEntry>>{},
    this.message,
    this.error,
    this.unreadableDays = 0,
    this.unreadableExtras = false,
  });

  factory JournalState.initial() => JournalState(
    status: JournalStatus.initial,
    selectedDateKey: JournalDateUtils.todayKey(),
  );

  final JournalStatus status;
  final String selectedDateKey;
  final JournalEntries entries;
  final String? message;
  final String? error;
  final int unreadableDays;
  final bool unreadableExtras;
  bool get needsRecovery => unreadableDays > 0 || unreadableExtras;

  List<JournalEntry> get selectedEntries =>
      entries[selectedDateKey] ?? const <JournalEntry>[];

  JournalState copyWith({
    JournalStatus? status,
    String? selectedDateKey,
    JournalEntries? entries,
    String? message,
    String? error,
    bool clearMessage = false,
    bool clearError = false,
    int? unreadableDays,
    bool? unreadableExtras,
  }) {
    return JournalState(
      status: status ?? this.status,
      selectedDateKey: selectedDateKey ?? this.selectedDateKey,
      entries: entries ?? this.entries,
      message: clearMessage ? null : (message ?? this.message),
      error: clearError ? null : (error ?? this.error),
      unreadableDays: unreadableDays ?? this.unreadableDays,
      unreadableExtras: unreadableExtras ?? this.unreadableExtras,
    );
  }
}
