import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/theme_accents.dart';
import '../../core/constants/theme_extras.dart';
import '../../core/constants/theme_tokens.dart';
import '../../core/i18n/app_strings.dart';
import '../../data/datasources/preferences.dart';
import '../../domain/services/review_prompt.dart';
import 'app_dialog.dart';

/// Vite `ReviewModal.jsx` + `useReviewPrompt.js` karşılığı.
///
/// - kabul/ret/arka plan/Escape her hâlde `memoria_review_prompt_state.done`
///   alanını true yapar;
/// - kabul Play Store sayfasını dış tarayıcıda açar;
/// - ortak `showMemoriaDialog` kabuğunu, Vite panel genişliği olan 340 px ile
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
    maxWidth: 340,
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
    final Future<bool> Function(Uri url) open = launcher ??
        (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    await open(url);
  }
}

class ReviewModal extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final ThemeExtras extras = tokens.extras;
    final AccessibleAccentFill fill =
        ThemeAccents.accessibleAccentFill(tokens.id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Vite: 🕊️ 56px daire, rgba(212,160,23,.15) zemin + .3 kenar.
        Container(
          width: 56,
          height: 56,
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x26D4A017),
            border: Border.all(color: const Color(0x4DD4A017)),
          ),
          alignment: Alignment.center,
          child: const Text('🕊️', style: TextStyle(fontSize: 26)),
        ),
        Text(
          strings.reviewTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.01,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          strings.reviewDesc,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.55,
            color: extras.modalSubtext,
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(colors: <Color>[fill.start, fill.end]),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x40D4A017),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onAccept,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  child: Text(
                    strings.reviewAccept,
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
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: onDecline,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 11,
              ),
            ),
            child: Text(
              strings.reviewDecline,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: extras.modalSubtext,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
