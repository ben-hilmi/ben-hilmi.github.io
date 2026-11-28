import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_log.dart';
import 'ad_repository_context.dart';

/// UMP onay akışını yönetir; önbellek temizliğini enjekte edilen callback
/// yapar, böylece reklam denetleyicilerinin sırası tek yerde kalır.
class AdMobConsentController {
  AdMobConsentController({
    required this.context,
    required this.onConsentWithdrawal,
    this.onConsentGranted,
    this.tagForUnderAgeOfConsent = false,
  });

  final AdRepositoryContext context;
  final void Function() onConsentWithdrawal;
  final Future<void> Function()? onConsentGranted;
  final bool tagForUnderAgeOfConsent;

  bool get canRequestAds => context.canRequestAds;

  Future<void> requestConsentUpdate() async {
    if (context.disposed) return;
    final int generation = ++context.consentGeneration;
    final Completer<void> done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(
        tagForUnderAgeOfConsent: tagForUnderAgeOfConsent,
      ),
      () async {
        try {
          await ConsentForm.loadAndShowConsentFormIfRequired((
            FormError? error,
          ) {
            if (error != null) {
              logAdWarning(StateError('UMP consent form failed'));
            }
          });
          final bool canRequest = await ConsentInformation.instance
              .canRequestAds();
          if (context.isCurrentConsent(generation)) {
            context.consentChecked = canRequest;
            if (canRequest) {
              // SDK yalnızca UMP izni sonrası başlar; privacy formuyla sonradan
              // verilen onay da aynı yolu kullanır.
              await onConsentGranted?.call();
            } else {
              onConsentWithdrawal();
            }
          }
        } on Object catch (error, stack) {
          logAdWarning(error, stack);
          if (context.isCurrentConsent(generation)) {
            context.consentChecked = false;
          }
        } finally {
          if (!done.isCompleted) done.complete();
        }
      },
      (FormError error) {
        // UMP başarısızsa reklam isteği atılmaz (PRD §12.1).
        if (context.isCurrentConsent(generation)) {
          context.consentChecked = false;
        }
        if (!done.isCompleted) done.complete();
      },
    );
    await done.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {
        if (context.isCurrentConsent(generation)) {
          context.consentChecked = false;
        }
      },
    );
  }

  Future<void> showPrivacyOptionsForm() async {
    if (context.disposed) return;
    final int generation = ++context.consentGeneration;
    final Completer<void> checked = Completer<void>();
    try {
      await ConsentForm.showPrivacyOptionsForm((FormError? error) {
        if (error != null) {
          logAdWarning(StateError('UMP privacy form failed'));
        }
        // Form kapandıktan sonra SDK iznini yeniden oku: kullanıcı onayı
        // geri çekmiş olabilir. Callback dispose sonrası gelirse yoksay.
        unawaited(() async {
          final bool canRequest = await ConsentInformation.instance
              .canRequestAds();
          if (context.isCurrentConsent(generation)) {
            context.consentChecked = canRequest;
            if (canRequest) {
              // SDK yalnızca UMP izni sonrası başlar; privacy formuyla sonradan
              // verilen onay da aynı yolu kullanır.
              await onConsentGranted?.call();
            } else {
              onConsentWithdrawal();
            }
          }
          if (!checked.isCompleted) checked.complete();
        }());
      });
      await checked.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      );
    } on Object catch (error, stack) {
      // Form açılamazsa UI bilgi mesajı gösterir (Vite aynı davranışı uygular).
      logAdWarning(error, stack);
      if (!checked.isCompleted) checked.complete();
    }
  }
}
