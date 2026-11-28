import 'package:material_ui/material_ui.dart';

import 'package:memoria_flutter/app.dart';
import 'package:memoria_flutter/core/constants/ad_constants.dart';
import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/crypto/key_manager.dart';
import 'package:memoria_flutter/core/error/global_error_handler.dart';
import 'package:memoria_flutter/data/datasources/preferences.dart';
import 'package:memoria_flutter/data/datasources/secure_storage.dart';
import 'package:memoria_flutter/data/repositories/iap_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/journal_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/security_repository_impl.dart';
import 'package:memoria_flutter/data/repositories/theme_repository_impl.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';

import 'fake_ad_repository.dart';
import 'in_memory_day_store.dart';

typedef Faz3AppBundle = ({
  Widget app,
  JournalRepositoryImpl journal,
  ThemeRepositoryImpl theme,
  InMemoryPreferencesStore preferences,
  FakeAdRepository ads,
  FakeIapRepository iap,
  PdfExportService pdfExport,
});

Faz3AppBundle buildFaz3App({
  String language = 'tr',
  Set<String> purchasedThemes = const <String>{},
  bool rewardedSucceeds = true,
  bool iapStoreUnavailable = false,
  Map<String, String>? iapPrices,
  CrashReporter? crashReporter,
  bool onboardingDone = true,
  PdfExportService? pdfExport,
  JournalRepositoryImpl? journalRepository,
}) {
  final InMemoryPreferencesStore preferences = InMemoryPreferencesStore(
    onboardingDone
        ? <String, String>{AppConstants.prefOnboardedV8: 'true'}
        : null,
  );
  final JournalRepositoryImpl journal =
      journalRepository ??
      JournalRepositoryImpl(
        dayStore: InMemoryDayStore(),
        keyManager: KeyManager(InMemoryKeyStore()),
      );
  final ThemeRepositoryImpl theme = ThemeRepositoryImpl(
    preferences: preferences,
    rewards: InMemorySecureKeyValueStore(),
    purchasedThemeIds: purchasedThemes,
  );
  final FakeAdRepository ads = FakeAdRepository(
    rewardedSucceeds: rewardedSucceeds,
  );
  final FakeIapRepository iap = FakeIapRepository(
    purchased: <String>{
      for (final String id in purchasedThemes)
        if (AdConstants.skuForThemeId(id) != null)
          AdConstants.skuForThemeId(id)!,
    },
    storeUnavailable: iapStoreUnavailable,
    prices: iapPrices ?? FakeIapRepository.defaultPrices,
  );

  // Gerçek uygulamadaki IAP → tema köprüsü test ortamında da kurulur.
  iap.purchased.listen((Set<String> skus) {
    theme.setPurchasedThemeIds(<String>{
      for (final String sku in skus)
        if (AdConstants.themeIdForSku(sku) != null)
          AdConstants.themeIdForSku(sku)!,
    });
  });

  return (
    app: MemoriaApp(
      journalRepository: journal,
      themeRepository: theme,
      preferences: preferences,
      securityRepository: const NoOpSecurityRepository(),
      adRepository: ads,
      iapRepository: iap,
      crashReporter: crashReporter ?? CrashReporter(),
      language: language,
      pdfExport: pdfExport ?? const NoOpPdfExportService(),
    ),
    journal: journal,
    theme: theme,
    preferences: preferences,
    ads: ads,
    iap: iap,
    pdfExport: pdfExport ?? const NoOpPdfExportService(),
  );
}
