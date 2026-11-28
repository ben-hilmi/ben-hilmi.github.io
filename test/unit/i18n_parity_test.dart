import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/i18n/app_locale.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/core/i18n/backup_strings.dart';
import 'package:memoria_flutter/core/i18n/lock_strings.dart';
import 'package:memoria_flutter/core/i18n/timeline_strings.dart';
import 'package:memoria_flutter/core/i18n/v120_copy.dart';
import 'package:memoria_flutter/core/utils/date_labels.dart';

const List<String> _catalogLanguages = <String>[
  'tr',
  'en',
  'de',
  'ja',
  'ko',
  'zh',
  'pt',
];

final RegExp _placeholderPattern = RegExp(r'\{[A-Za-z][A-Za-z0-9_]*\}');

List<String> _placeholders(String value) =>
    _placeholderPattern.allMatches(value).map((Match m) => m.group(0)!).toList()
      ..sort();

void main() {
  group('i18n katalog parity', () {
    test('katalog anahtar sayıları ve sıraları sabit', () {
      expect(AppStrings.keys, hasLength(227));
      expect(BackupStrings.keys, hasLength(48));
      expect(LockStrings.keys, hasLength(15));
      expect(V120Copy.keys, hasLength(15));
      expect(AppLocale.languages, _catalogLanguages);
      expect(AppConstants.supportedLanguages, containsAll(_catalogLanguages));
    });

    test('kullanıcı metinlerinde emoji ikon kullanılmaz', () {
      final RegExp emoji = RegExp(
        r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
        unicode: true,
      );
      for (final String language in _catalogLanguages) {
        final AppStrings app = AppStrings(language);
        for (final String key in AppStrings.keys) {
          expect(
            emoji.hasMatch(app.value(key)),
            isFalse,
            reason: '$language/$key',
          );
        }
        for (final String key in V120Copy.keys) {
          expect(
            emoji.hasMatch(V120Copy(language).value(key)),
            isFalse,
            reason: '$language/v120/$key',
          );
        }
      }
    });

    test('her dilde aynı anahtar seti ve boş olmayan değerler', () {
      for (final String language in _catalogLanguages) {
        final AppStrings app = AppStrings(language);
        for (final String key in AppStrings.keys) {
          expect(app.value(key).trim(), isNotEmpty, reason: '$language/$key');
        }
        for (final String key in BackupStrings.keys) {
          expect(
            BackupStrings(language).value(key).trim(),
            isNotEmpty,
            reason: '$language/backup/$key',
          );
        }
        for (final String key in LockStrings.keys) {
          expect(
            LockStrings(language).value(key).trim(),
            isNotEmpty,
            reason: '$language/lock/$key',
          );
        }
        for (final String key in V120Copy.keys) {
          expect(
            V120Copy(language).value(key).trim(),
            isNotEmpty,
            reason: '$language/v120/$key',
          );
        }
      }
    });

    test('placeholder imzaları dilden bağımsız', () {
      for (final String language in _catalogLanguages) {
        final AppStrings app = AppStrings(language);
        for (final String key in AppStrings.keys) {
          expect(
            _placeholders(app.value(key)),
            _placeholders(AppStrings.tr.value(key)),
            reason: '$language/$key',
          );
        }
        for (final String key in BackupStrings.keys) {
          expect(
            _placeholders(BackupStrings(language).value(key)),
            _placeholders(BackupStrings('tr').value(key)),
            reason: '$language/backup/$key',
          );
        }
        for (final String key in LockStrings.keys) {
          expect(
            _placeholders(LockStrings(language).value(key)),
            _placeholders(LockStrings('tr').value(key)),
            reason: '$language/lock/$key',
          );
        }
      }
    });

    test('tüm kataloglar bölge kodlarını aynı şekilde normalize eder', () {
      for (final String key in V120Copy.keys) {
        expect(V120Copy('pt-BR').value(key), V120Copy('pt').value(key));
        expect(V120Copy('en-US').value(key), V120Copy('en').value(key));
        expect(V120Copy('xx').value(key), V120Copy('tr').value(key));
      }
      for (final String key in BackupStrings.keys) {
        expect(
          BackupStrings('pt-BR').value(key),
          BackupStrings('pt').value(key),
        );
      }
      for (final String key in LockStrings.keys) {
        expect(LockStrings('xx').value(key), LockStrings('tr').value(key));
      }
    });

    test('kataloglar arası tekrar eden anahtarlar korunur', () {
      // Backup/Lock metinleri Vite'nin ayrı v120 sözlüklerinden gelir; bazı
      // dillerde AppStrings ile farklı yazım olması beklenir. Burada anahtar
      // kaybını engelliyoruz; çeviriyi tek kaynağa zorla taşımıyoruz.
      for (final String language in _catalogLanguages) {
        final BackupStrings backup = BackupStrings(language);
        final LockStrings lock = LockStrings(language);
        expect(backup.unreadable.trim(), isNotEmpty, reason: language);
        expect(backup.keyUnavailable.trim(), isNotEmpty, reason: language);
        expect(backup.cancel.trim(), isNotEmpty, reason: language);
        expect(lock.lockUnlock.trim(), isNotEmpty, reason: language);
        expect(
          AppStrings(language).unlock.trim(),
          isNotEmpty,
          reason: language,
        );
      }
    });

    test('tablo dışı metinler tüm dillerde üretilir', () {
      for (final String language in _catalogLanguages) {
        final AppStrings strings = AppStrings(language);
        for (final int difference in <int>[-2, -1, 0, 1, 2]) {
          if (difference != 0) {
            expect(
              strings.relativeYear(difference).trim(),
              isNotEmpty,
              reason: '$language/$difference',
            );
          }
        }
        expect(strings.onboardingStep(1, 4), contains('1'));
        expect(strings.onboardingStep(1, 4), contains('4'));
      }
    });

    test('timeline ay adları DateLabels ile aynı', () {
      for (final String language in _catalogLanguages) {
        expect(
          TimelineStrings(language).months,
          DateLabels.months[language],
          reason: language,
        );
      }
    });
  });
}
