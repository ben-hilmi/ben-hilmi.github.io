import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/i18n/app_locale.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';
import 'package:memoria_flutter/core/i18n/locale_row.dart';
import 'package:memoria_flutter/core/i18n/timeline_strings.dart';
import 'package:memoria_flutter/core/utils/date_labels.dart';
import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';

void main() {
  test('çeviri satırı sırası sabit ve AppStrings ile uyumlu', () {
    expect(AppLocale.languages, <String>[
      'tr',
      'en',
      'de',
      'ja',
      'ko',
      'zh',
      'pt',
    ]);
    expect(
      AppLocale.languages.toSet(),
      AppConstants.supportedLanguages.toSet(),
    );
    expect(
      const LocaleRow('k', 'a', 'b', 'c', 'd', 'e', 'f', 'g').values,
      <String>['a', 'b', 'c', 'd', 'e', 'f', 'g'],
    );

    // pt/ja/ko/zh kayması, AppConstants.supportedLanguages sırası yanlış
    // kullanıldığında ortaya çıkar; bu yüzden satır indisi ayrıdır.
    expect(const AppStrings('pt').lockedTitle, 'Memoria bloqueada');
    expect(const AppStrings('ja').lockedTitle, 'Memoria はロックされています');
  });

  test('bölge kodları normalize olur, bilinmeyen dil Türkçe ye düşer', () {
    expect(AppLocale.canonical('en-US'), 'en');
    expect(AppLocale.canonical(' TR '), 'tr');
    expect(AppLocale.canonical('pt-BR'), 'pt');
    expect(AppLocale.canonical('xx'), 'tr');
    expect(AppLocale.index('xx'), 0);
    expect(AppLocale.index('de-DE'), 2);
    expect(AppLocale.index('zh-Hans'), 5);
    expect(AppLocale.index('pt'), 6);
    expect(const TimelineStrings('en-GB').days.first, 'Sunday');
    expect(const TimelineStrings('zh-Hans').monthYearLabel(2026, 3), '2026年3月');
    expect(const TimelineStrings('xx').days.first, 'Pazar');
    expect(DateLabels.monthName(3, 'pt-BR'), 'Março');
    expect(DateLabels.format('2026-03-05', 'en-US'), '3/5/2026');
    expect(DateLabels.format('2026-03-05', 'xx'), '5.3.2026');
    expect(
      PdfExportRequest.month(
        entries: const <String, List<JournalEntry>>{},
        monthPrefix: '2026-03-',
        language: 'pt-BR',
        today: DateTime(2026, 3, 5),
      ).backupNotesLabel,
      startsWith('Notas de backup'),
    );
  });
}
