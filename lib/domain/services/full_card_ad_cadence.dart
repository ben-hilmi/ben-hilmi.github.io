import 'dart:convert';

import '../../core/constants/app_constants.dart';

/// Vite `fullCardAdCadence.js` birebir Dart portu.
///
/// Full-card native reklamın kadansı: günde 5 farklı yatay gezinmede ilk
/// reklam, sonrasında her 8 yatay gezinmede bir tekrar. Yalnızca yatay
/// (`axis == 'horizontal'`) gezinmeler `progress`'i artırır; daha önce
/// ziyaret edilen bir tarih tekrar sayılmaz.
class FullCardCadence {
  const FullCardCadence({
    required this.version,
    required this.day,
    required this.visited,
    required this.progress,
    required this.hasShown,
  });

  final int version;
  final String day;
  final List<String> visited;
  final int progress;
  final bool hasShown;

  /// Vite `freshCadence(day, anchor)`.
  factory FullCardCadence.fresh(String day, String anchor) => FullCardCadence(
    version: AppConstants.fullCardCadenceVersion,
    day: day,
    visited: <String>[anchor],
    progress: 0,
    hasShown: false,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'version': version,
    'day': day,
    'visited': visited,
    'progress': progress,
    'hasShown': hasShown,
  };

  /// Vite `readCadence` doğrulaması; geçersiz girdi `null` döner.
  static FullCardCadence? fromJson(Object? value) {
    if (value is! Map) return null;
    final Object? version = value['version'];
    final Object? day = value['day'];
    final Object? hasShown = value['hasShown'];
    final Object? visited = value['visited'];
    final Object? progress = value['progress'];
    if ((version != 1 && version != 2) ||
        day is! String ||
        hasShown is! bool ||
        visited is! List ||
        visited.length > AppConstants.maxVisitedCadenceDates ||
        !visited.every(_validDateKey) ||
        progress is! int ||
        progress < 0 ||
        progress > visited.length) {
      return null;
    }
    return FullCardCadence(
      version: version as int,
      day: day,
      visited: List<String>.unmodifiable(visited.cast<String>()),
      progress: progress,
      hasShown: hasShown,
    );
  }

  static bool _validDateKey(Object? key) =>
      key is String && RegExp(r'^-?\d{1,6}-\d{2}-\d{2}$').hasMatch(key);
}

/// Vite `seedCadence(state, day, dateKey)`.
FullCardCadence seedCadence(
  FullCardCadence? state,
  String day,
  String dateKey,
) {
  if (state == null || state.day != day) {
    return FullCardCadence.fresh(day, dateKey);
  }
  if (state.visited.contains(dateKey)) return state;
  return FullCardCadence(
    version: state.version,
    day: state.day,
    visited: <String>[...state.visited, dateKey],
    progress: state.progress,
    hasShown: state.hasShown,
  );
}

/// Vite `readCadence(storage, day, anchor)`. Ham JSON metni verilir.
FullCardCadence readCadence(String? raw, String day, String anchor) {
  try {
    final Object? value = raw == null ? null : jsonDecode(raw);
    final FullCardCadence? parsed = FullCardCadence.fromJson(value);
    if (parsed != null && parsed.day == day) {
      // Version 1 tüm tarihleri tutardı; son reklamdan sonrasını ayırt edemez.
      if (parsed.version == 1 && parsed.hasShown) {
        return FullCardCadence(
          version: 2,
          day: day,
          visited: <String>[anchor],
          progress: 0,
          hasShown: true,
        );
      }
      return seedCadence(
        FullCardCadence(
          version: 2,
          day: parsed.day,
          visited: parsed.visited.toSet().toList(),
          progress: parsed.progress,
          hasShown: parsed.hasShown,
        ),
        day,
        anchor,
      );
    }
  } catch (_) {
    // Bozuk/erişilemez bir reklam tercihi günlüğü asla engellememeli.
  }
  return FullCardCadence.fresh(day, anchor);
}

/// Vite `visitDay(state, { day, from, to, axis })`.
FullCardCadence visitDay(
  FullCardCadence state, {
  required String day,
  required String from,
  required String to,
  required String axis,
}) {
  final FullCardCadence base = seedCadence(state, day, from);
  if (base.visited.contains(to)) return base;
  return FullCardCadence(
    version: base.version,
    day: base.day,
    visited: <String>[...base.visited, to],
    progress: base.progress + (axis == 'horizontal' ? 1 : 0),
    hasShown: base.hasShown,
  );
}

/// Full-card native reklamın kadansı: Günde 2 farklı yatay gezinmede ilk
/// reklam, sonrasında her 5 farklı yatay gezinmede bir tekrar (2 -> 7 -> 12...).
/// Yalnızca yatay (`axis == 'horizontal'`) gezinmeler `progress`'i artırır; daha önce
/// ziyaret edilen bir tarih tekrar sayılmaz.
bool cadenceDue(FullCardCadence state) =>
    state.progress >= (state.hasShown ? 5 : 2);

/// Vite `recordCadencePresentation(state, { day, anchor, sinceOpen })`.
FullCardCadence recordCadencePresentation(
  FullCardCadence state, {
  required String day,
  required String anchor,
  required FullCardCadence sinceOpen,
}) {
  final FullCardCadence base = sinceOpen.day == day ? sinceOpen : state;
  final FullCardCadence seeded = seedCadence(base, day, anchor);
  return FullCardCadence(
    version: seeded.version,
    day: seeded.day,
    visited: seeded.visited,
    progress: 0,
    hasShown: true,
  );
}
