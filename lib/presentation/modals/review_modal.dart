import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/memoria_geometry.dart';
import '../../core/constants/semantic_colors.dart';
import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../core/utils/memoria_feedback.dart';
import '../../core/utils/motion.dart';
import '../../data/datasources/preferences.dart';
import '../../domain/services/review_prompt.dart';
import 'app_dialog.dart';

/// Vite `ReviewModal.jsx` + `useReviewPrompt.js` karşılığı.
///
/// - kabul/ret/arka plan/Escape her hâlde `memoria_review_prompt_state.done`
///   alanını true yapar;
/// - kabul Play Store sayfasını dış tarayıcıda açar;
/// - ortak `showMemoriaDialog` kabuğunu, Vite panel genişliği olan 360 px ile
///   ve dikey ortalamayla kullanır.
Future<void> showReviewModal({
  required BuildContext context,
  required ThemeTokens tokens,
  required AppStrings strings,
  required PreferencesStore prefs,
  Future<bool> Function(Uri url)? launcher,
}) async {
  final bool? accepted = await showMemoriaDialog<bool>(
    context: context,
    tokens: tokens,
    semanticLabel: strings.reviewTitle,
    maxWidth: MemoriaGeometry.reviewDialogMaxWidth,
    alignment: Alignment.center,
    builder: (BuildContext context) => ReviewModal(
      strings: strings,
      tokens: tokens,
      onAccept: () => Navigator.of(context).pop(true),
      onDecline: () => Navigator.of(context).pop(false),
    ),
  );

  // Her çıkış yolu kalıcı olarak "işlem görüldü" işaretlenir (Vite
  // `markReviewDismissedOrDone` / `openPlayStoreReview`).
  final ReviewState current = ReviewState.fromRaw(
    await prefs.read(ReviewPrompt.storageKey),
  );
  await prefs.write(ReviewPrompt.storageKey, current.markDone().raw);

  if (accepted == true) {
    final Uri url = Uri.parse(ReviewPrompt.playStoreUrl);
    final Future<bool> Function(Uri url) open =
        launcher ??
        (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    await open(url);
  }
}

class ReviewModal extends StatefulWidget {
  const ReviewModal({
    super.key,
    required this.strings,
    required this.tokens,
    required this.onAccept,
    required this.onDecline,
  });

  final AppStrings strings;
  final ThemeTokens tokens;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  State<ReviewModal> createState() => _ReviewModalState();
}

class _ReviewModalState extends State<ReviewModal> {
  bool _accepting = false;
  bool _declining = false;

  void _accept() {
    if (_accepting || _declining) return;
    MemoriaFeedback.kind(FeedbackKind.tap);
    setState(() => _accepting = true);
    widget.onAccept();
  }

  void _decline() {
    if (_accepting || _declining) return;
    MemoriaFeedback.kind(FeedbackKind.nav);
    setState(() => _declining = true);
    widget.onDecline();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens tokens = widget.tokens;
    final ThemeExtras extras = tokens.extras;
    final AccessibleAccentFill fill = ThemeAccents.accessibleAccentFill(
      tokens.id,
    );
    final Color badgeColor = MemoriaSemanticColors.warning(tokens.id);
    const double radius = MemoriaGeometry.modalRadiusCompact * .7;
    final Duration duration = motionDuration(
      context,
      MemoriaGeometry.ghostTransition,
    );
    final Curve curve = motionCurve(context, smoothOutCurve);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Vite: 🕊️ 56px daire, rgba(212,160,23,.15) zemin + .3 kenar.
        // Sabit altın yerine tema uyumlu uyarı/aksan rengi kullanılır.
        AnimatedScale(
          scale: _accepting ? .96 : 1,
          duration: duration,
          curve: curve,
          child: Container(
            width: 56,
            height: 56,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: badgeColor.withValues(alpha: .15),
              border: Border.all(color: badgeColor.withValues(alpha: .3)),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 28,
              color: badgeColor,
            ),
          ),
        ),
        Text(
          widget.strings.reviewTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.01,
            color: extras.modalText,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          widget.strings.reviewDesc,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.55,
            color: extras.modalSubtext,
          ),
        ),
        const SizedBox(height: 20),
        Semantics(
          button: true,
          label: widget.strings.reviewAccept,
          child: AnimatedScale(
            scale: _accepting ? .98 : 1,
            duration: duration,
            curve: curve,
            child: SizedBox(
              width: double.infinity,
              height: MemoriaGeometry.minimumTouchTarget,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  gradient: LinearGradient(
                    colors: <Color>[fill.start, fill.end],
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: badgeColor.withValues(alpha: .28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(radius),
                    onTap: _accept,
                    child: Center(
                      child: Text(
                        widget.strings.reviewAccept,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: fill.color,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          label: widget.strings.reviewDecline,
          child: SizedBox(
            width: double.infinity,
            height: MemoriaGeometry.minimumTouchTarget,
            child: TextButton(
              onPressed: _decline,
              style: TextButton.styleFrom(
                foregroundColor: extras.modalSubtext,
                padding: const EdgeInsets.symmetric(
                  horizontal: MemoriaGeometry.modalPadding,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
              child: AnimatedOpacity(
                opacity: _declining ? .6 : 1,
                duration: duration,
                curve: curve,
                child: Text(
                  widget.strings.reviewDecline,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: extras.modalSubtext,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
