import 'package:material_ui/material_ui.dart';

import '../../core/constants/memoria_geometry.dart';

/// Modal başlıklarında kullanılan ortak kapatma hedefi.
///
/// Dokunma alanı her zaman [MemoriaGeometry.modalCloseHit] (48×48); ikon
/// boyutu ve rengi çağıran yüzeye göre değişir. Semantik düğme rolü ve etiketi
/// tek noktada tanımlanır; `IconButton` tooltip'i görsel olarak korunur.
class MemoriaCloseButton extends StatelessWidget {
  const MemoriaCloseButton({
    super.key,
    required this.buttonKey,
    required this.label,
    required this.onTap,
    required this.color,
    this.iconSize = 16,
  });

  /// Testler ve yönlendirme için iç `IconButton` anahtarı.
  final Key buttonKey;
  final String label;
  final VoidCallback onTap;
  final Color color;
  final double iconSize;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: SizedBox(
      width: MemoriaGeometry.modalCloseHit,
      height: MemoriaGeometry.modalCloseHit,
      child: ExcludeSemantics(
        child: IconButton(
          key: buttonKey,
          padding: EdgeInsets.zero,
          tooltip: label,
          onPressed: onTap,
          icon: Icon(Icons.close_rounded, size: iconSize, color: color),
        ),
      ),
    ),
  );
}
