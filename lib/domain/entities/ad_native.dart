import 'package:flutter/widgets.dart';

/// Vite `fullCardNativeAdConfig.js` — iki ayrı native yerleşimi.
enum AdNativePlacement { homeNative, feedNative }

enum AdNativeStatus { idle, loading, ready, failed, suspended }

enum AdNativeGesture { presented, start, move, settle, dismiss }

/// Android `NativeAdFactory` için tema ve yerelleştirilmiş metin paketi.
///
/// Vite `NativeSponsoredSlot.jsx` renkleri `C` temasından, etiketleri `dict`
/// üzerinden native tarafa geçirir. Flutter tarafında aynı bilgi taşınır.
class AdNativeStyle {
  const AdNativeStyle({
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.accentSoft,
    required this.border,
    required this.sponsored,
    required this.dismissLabel,
    this.badgeTextSp = 11,
    this.advertiserTextSp = 11,
    this.dismissTextSp = 11,
  });

  final int background;
  final int surface;
  final int textPrimary;
  final int textSecondary;
  final int accent;
  final int accentSoft;
  final int border;
  final String sponsored;
  final String dismissLabel;
  final double badgeTextSp;
  final double advertiserTextSp;
  final double dismissTextSp;

  Map<String, Object> toMap() => <String, Object>{
    'background': background,
    'surface': surface,
    'textPrimary': textPrimary,
    'textSecondary': textSecondary,
    'accent': accent,
    'accentSoft': accentSoft,
    'border': border,
    'sponsored': sponsored,
    'dismissLabel': dismissLabel,
    'badgeTextSp': badgeTextSp,
    'advertiserTextSp': advertiserTextSp,
    'dismissTextSp': dismissTextSp,
  };
}

class AdNativeEvent {
  const AdNativeEvent({
    required this.placement,
    required this.status,
    this.slotId,
    this.expiresAt,
    this.gesture,
    this.direction,
    this.progress,
    this.settled,
    this.error,
  });

  final AdNativePlacement placement;
  final AdNativeStatus status;
  final String? slotId;
  final DateTime? expiresAt;
  final AdNativeGesture? gesture;
  final String? direction;
  final double? progress;
  final bool? settled;
  final String? error;
}

/// `google_mobile_ads.NativeAd` örneğini widget katmanından gizleyen sözleşme.
abstract interface class AdNativeView {
  Widget build({Key? key, required double width, required double height});

  void dispose();
}
