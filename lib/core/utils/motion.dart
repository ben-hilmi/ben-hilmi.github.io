import 'package:material_ui/material_ui.dart';

import '../constants/memoria_geometry.dart';

/// Web'deki `@media (prefers-reduced-motion: reduce)` kurallarının Flutter
/// karşılığı. `accessibility.css:16-46` ve `responsive.css:47-69` içindeki
/// tüm dekoratif animasyonlar bu kapıdan geçer.
bool reduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Reduced-motion açıksa süreyi sıfırlar, aksi halde olduğu gibi döndürür.
Duration motionDuration(BuildContext context, Duration duration) =>
    reduceMotion(context) ? Duration.zero : duration;

/// Reduced-motion açıksa eğriyi doğrusal yapar (süre zaten sıfırdır).
Curve motionCurve(BuildContext context, Curve curve) =>
    reduceMotion(context) ? Curves.linear : curve;

/// Web `cubic-bezier(.34, 1.56, .64, 1)` (overshoot) karşılığı.
const Curve cardSpringCurve = Curves.easeOutBack;

/// Web `cubic-bezier(.16, 1, .3, 1)` karşılığı.
const Curve smoothOutCurve = Curves.easeOutCubic;

/// Web `cubic-bezier(.333333, .666667, .666667, 1)` karşılığı.
const Curve adArrivalCurve = Curves.easeOutCubic;

/// Tema geçişlerinde kullanılan standart süre.
Duration themeDuration(BuildContext context) =>
    motionDuration(context, MemoriaGeometry.themeTransition);
