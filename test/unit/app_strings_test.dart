import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/i18n/app_strings.dart';

void main() {
  test('7 dilin tamamı tüm anahtarları boş olmadan tanımlıyor', () {
    expect(AppConstants.supportedLanguages, hasLength(7));
    for (final String code in AppConstants.supportedLanguages) {
      final AppStrings s = AppStrings(code);
      for (final String key in AppStrings.keys) {
        expect(
          s.value(key).trim(),
          isNotEmpty,
          reason: '$code / $key boş çeviri',
        );
      }
    }
  });

  test('bilinmeyen dil kodu Türkçe ye düşer', () {
    expect(const AppStrings('xx').value('settings'), 'Ayarlar');
    expect(const AppStrings('pt').lockedTitle, 'Memoria bloqueada');
  });

  test('çöküş ekranı başlığı 7 dilde doğru', () {
    expect(const AppStrings('tr').crashTitle, 'Bir Şeyler Ters Gitti');
    expect(const AppStrings('en').crashTitle, 'Something Went Wrong');
    expect(const AppStrings('de').crashTitle, 'Etwas ist schiefgelaufen');
    expect(const AppStrings('ja').crashTitle, '問題が発生しました');
    expect(const AppStrings('ko').crashTitle, '문제가 발생했습니다');
    expect(const AppStrings('zh').crashTitle, '出现了问题');
    expect(const AppStrings('pt').crashTitle, 'Algo deu errado');
  });

  test('composer ipucu 7 dilde doğru', () {
    expect(const AppStrings('tr').composerHint, 'Bugüne bir not bırak...');
    expect(const AppStrings('en').composerHint, 'Write something...');
    expect(const AppStrings('de').composerHint, 'Etwas schreiben...');
    expect(const AppStrings('ja').composerHint, 'メモを書く...');
    expect(const AppStrings('ko').composerHint, '메모를 쓰세요...');
    expect(const AppStrings('zh').composerHint, '写点什么...');
    expect(const AppStrings('pt').composerHint, 'Escreva uma memória...');
  });

  test('rastgele anı ve boş depo metinleri v120 sözlüğüyle aynı', () {
    expect(const AppStrings('tr').randomMemory, 'Rastgele Bir Anı');
    expect(const AppStrings('en').randomMemory, 'Random Memory');
    expect(const AppStrings('de').randomMemory, 'Zufällige Erinnerung');
    expect(const AppStrings('ja').randomMemory, 'ランダムな思い出');
    expect(const AppStrings('ko').randomMemory, '랜덤 추억');
    expect(const AppStrings('zh').randomMemory, '随机回忆');
    expect(const AppStrings('pt').randomMemory, 'Memória Aleatória');

    expect(const AppStrings('tr').emptyText, 'Henüz anı yok');
    expect(const AppStrings('en').emptyText, 'No memories yet');
    expect(const AppStrings('de').emptyText, 'Noch keine Erinnerungen');
    expect(const AppStrings('ja').emptyText, '思い出はまだありません');
    expect(const AppStrings('ko').emptyText, '아직 추억이 없습니다');
    expect(const AppStrings('zh').emptyText, '暂无回忆');
    expect(const AppStrings('pt').emptyText, 'Nenhuma memória ainda');
  });

  test('MorphFab iki satırlık metinleri v120 sözlüğüyle aynı', () {
    expect(const AppStrings('tr').todayWord, 'BUGÜN');
    expect(const AppStrings('tr').returnWord, 'DÖN');
    expect(const AppStrings('en').todayWord, 'TODAY');
    expect(const AppStrings('en').returnWord, 'BACK');
    expect(const AppStrings('de').returnWord, 'ZURÜCK');
    expect(const AppStrings('ja').returnWord, '戻る');
    expect(const AppStrings('ko').returnWord, '이동');
    expect(const AppStrings('zh').returnWord, '返回');
    expect(const AppStrings('pt').returnWord, 'VOLTAR');
  });

  test('yayınlanan v120 tema etiketleri ve dil adları yerel', () {
    expect(const AppStrings('en').themeLabel('midnight'), 'Midnight');
    expect(const AppStrings('tr').themeLabel('midnight'), 'Gece');
    expect(const AppStrings('tr').themeLabel('glass'), 'Fildişi');
    expect(const AppStrings('tr').themeLabel('sage'), 'Orman');
    expect(const AppStrings('tr').themeLabel('blossom'), 'Kiraz Çiçeği');
    expect(AppStrings.languageName('tr'), 'Türkçe');
    expect(AppStrings.languageName('ja'), '日本語');
    expect(AppStrings.languageName('pt'), 'Português');
  });

  test('notesCount İngilizcede tekil/çoğul ayrımı yapar', () {
    expect(const AppStrings('en').notesCount(1), '1 note');
    expect(const AppStrings('en').notesCount(2), '2 notes');
    expect(const AppStrings('tr').notesCount(1), '1 not');
    expect(const AppStrings('tr').notesCount(2), '2 not');
  });

  test('biçimli metinler tüm yer tutucuları doldurur', () {
    for (final String code in AppConstants.supportedLanguages) {
      final AppStrings s = AppStrings(code);
      expect(s.backupReady(3, 12), isNot(contains('{')));
      expect(s.imported(2, 1, 0), isNot(contains('{')));
      expect(s.notesCount(5), contains('5'));
      expect(s.retryIn(30), contains('30'));
      expect(s.lockedThemeTitle('Rose'), contains('Rose'));
    }
  });
}
