/// 7 dil için ortak çeviri satırı.
///
/// Dil sırası daima `tr, en, de, ja, ko, zh, pt` şeklindedir ve
/// `AppLocale.languages` ile aynıdır.
class LocaleRow {
  const LocaleRow(
    this.key,
    this.tr,
    this.en,
    this.de,
    this.ja,
    this.ko,
    this.zh,
    this.pt,
  );

  final String key;
  final String tr;
  final String en;
  final String de;
  final String ja;
  final String ko;
  final String zh;
  final String pt;

  List<String> get values => <String>[tr, en, de, ja, ko, zh, pt];
}
