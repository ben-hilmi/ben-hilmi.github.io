# Desteklenen platformlar

Bu proje Flutter `create` ile tüm platform iskeletleri üreterek başlamıştır.
Klasörlerin varlığı tek başına yayın desteği anlamına gelmez. Aşağıdaki
matris, iddia edilen desteği ve CI doğrulamasını netleştirir.

| Katman | Platform | Destek iddiası | CI doğrulaması |
|---|---|---|---|
| 1 | Android (API 24+, `com.memoriacards.app`) | Tam: migration, ads, IAP, biometrics, reminders, release AAB | format, analyze, test+coverage, golden, release AAB |
| 1b | iOS 13+ | Build doğrulaması hedefi; ads/IAP/biometrics için release owner onayı gerekir; legacy migration Android'e özeldir | Henüz yok (macOS runner önerilir) |
| 2 | Web, Linux, macOS, Windows | İskelet/best-effort; ads, IAP, biometrics ve migration garantisi yok; yayın yok | Henüz yok (compile smoke önerilir) |

## Neden klasörler korunuyor?

- `.metadata` tüm platformlarıFlutter migrate kaydı olarak listeler.
- Eklenti kayıtları (`flutter_secure_storage`, `sqflite`, `google_mobile_ads`,
  `local_auth`, `in_app_purchase`) platform klasörlerine yazılır.
- PRD'de iOS birinci, masaüstü/web ikinci katman hedef olarak tanımlıdır.
- Silme işlemi `flutter migrate` ve eklenti kayıtlarını bozmadan yapılamaz;
  sıfır fayda karşılığında yüksek churn üretir.

## Kurallar

1. Platform klasörleri bu depoda **silinmez**; yalnızca destek seviyesi
   dokümante edilir.
2. Tier 2 için compile smoke job'ları eklenene kadar "çalışıyor" denmez.
3. `web/index.html` gibi stock şablon dosyaları, web yayınına karar verilmeden
   önce markalanmalıdır.
4. Bir platform resmen düşürülürse bu ayrı bir PR'da yapılır: `.metadata`
   bilinçli güncellenir, plugin registrations temizlenir ve bu doküman
   değiştirilir.
