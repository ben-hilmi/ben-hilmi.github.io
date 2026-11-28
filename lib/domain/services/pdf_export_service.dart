import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/constants/app_constants.dart';
import '../../core/i18n/app_locale.dart';
import '../../core/utils/date_labels.dart';
import '../../data/models/journal_entry.dart';

/// Takvim modalındaki `handleDownloadPdf` sözleşmesi.
///
/// Vite `exportJournal('pdf', lang, dict, 'YYYY-MM-')` yalnızca görüntülenen
/// ayın notlarını alır; dosya adı `memoria_notlar_<ay>_<tarih>.pdf` biçimindedir.
abstract interface class PdfExportService {
  /// `true`: PDF paylaşıldı/kaydedildi. `false`: kullanıcı iptal etti.
  /// Gerçek hatalar exception olarak fırlatılır.
  Future<bool> exportMonth(PdfExportRequest request);
}

/// Testler ve PDF kapalıyken kullanılan güvenli varsayılan.
class NoOpPdfExportService implements PdfExportService {
  const NoOpPdfExportService();

  @override
  Future<bool> exportMonth(PdfExportRequest request) async => true;
}

/// Ay filtresi, dosya adı ve yerelleştirilmiş başlıkları içeren immutable istek.
class PdfExportRequest {
  const PdfExportRequest._({
    required this.entries,
    required this.monthPrefix,
    required this.language,
    required this.today,
  });

  factory PdfExportRequest.month({
    required JournalEntries entries,
    required String monthPrefix,
    required String language,
    DateTime? today,
  }) {
    final DateTime now = today ?? DateTime.now();
    return PdfExportRequest._(
      entries: Map<String, List<JournalEntry>>.fromEntries(
        entries.entries.where(
          (MapEntry<String, List<JournalEntry>> item) =>
              item.key.startsWith(monthPrefix) && item.value.isNotEmpty,
        ),
      ),
      monthPrefix: monthPrefix,
      language: language,
      today: now,
    );
  }

  final JournalEntries entries;
  final String monthPrefix;
  final String language;
  final DateTime today;

  /// Bölge kodları ve bilinmeyen diller için tek normalizasyon kaynağı.
  String get _code => AppLocale.canonical(language);

  /// Vite `_(new Date)` dosya damgası: `yyyyMMdd`.
  String get dateStamp =>
      '${today.year.toString().padLeft(4, '0')}'
      '${today.month.toString().padLeft(2, '0')}'
      '${today.day.toString().padLeft(2, '0')}';

  String get fileName =>
      'memoria_notlar_${monthPrefix.substring(0, 7)}_$dateStamp.pdf';

  /// Yayımlanan uygulamadaki `Backup Notes · <locale date>` başlığı.
  String get backupNotesLabel => switch (_code) {
    'tr' => 'Yedek Notlar · $_localeDate',
    'de' => 'Notizen sichern · $_localeDate',
    'ja' => 'バックアップノート · $_localeDate',
    'ko' => '백업 노트 · $_localeDate',
    'zh' => '备份笔记 · $_localeDate',
    'pt' => 'Notas de backup · $_localeDate',
    _ => 'Backup Notes · $_localeDate',
  };

  String get _localeDate {
    final String day = today.day.toString().padLeft(2, '0');
    final String month = today.month.toString().padLeft(2, '0');
    return switch (_code) {
      'en' => '$_monthName/$day/${today.year}',
      'ja' || 'zh' => '${today.year}/$month/$day',
      'ko' => '${today.year}. $month. $day.',
      _ => '$day.$month.${today.year}',
    };
  }

  String get _monthName => const <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][today.month - 1];

  /// PDF gün başlığı — Vite `formatEntryDate` ile aynı dil kuralları.
  String dayHeading(String dateKey) {
    final DateTime? date = DateTime.tryParse('${dateKey}T12:00:00');
    if (date == null) return dateKey;
    final String month = DateLabels.monthName(date.month, language);
    final String weekday = DateLabels.weekday(date, language);
    return switch (_code) {
      'ja' || 'zh' => '${date.year}年 ${date.month}月 ${date.day}日 · $weekday',
      'ko' => '${date.year}년 ${date.month}월 ${date.day}일 · $weekday',
      'en' => '$month ${date.day}, ${date.year} · $weekday',
      _ => '${date.day} $month ${date.year} · $weekday',
    };
  }
}

/// `printing` platformuna ait küçük sözleşme; unit testlerde taklit edilir.
abstract interface class PdfSharing {
  Future<bool> share(Uint8List bytes, String fileName);
}

/// Font yükleyici; üretimde `rootBundle`, testlerde dosya sistemi olabilir.
typedef PdfFontLoader = Future<ByteData> Function(String asset);

class PrintingPdfSharing implements PdfSharing {
  const PrintingPdfSharing();

  @override
  Future<bool> share(Uint8List bytes, String fileName) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return await const MethodChannel('com.memoriacards.app/platform')
              .invokeMethod<bool>('document.savePdf', <String, Object>{
                'bytes': bytes,
                'name': fileName,
              }) ??
          false;
    }
    return Printing.sharePdf(bytes: bytes, filename: fileName);
  }
}

/// Koyu tema + altın vurgulu, A4 dikey PDF üretir.
class PrintingPdfExportService implements PdfExportService {
  PrintingPdfExportService({
    PdfSharing? sharing,
    this.fontAsset = 'assets/fonts/Outfit-Variable.ttf',
    PdfFontLoader? fontLoader,
  }) : _sharing = sharing ?? const PrintingPdfSharing(),
       _fontLoader = fontLoader ?? rootBundle.load;

  final PdfSharing _sharing;
  final PdfFontLoader _fontLoader;
  final String fontAsset;

  static const PdfColor _bg = PdfColor.fromInt(0xFF0A0A0F);
  static const PdfColor _surface = PdfColor.fromInt(0xFF151519);
  static const PdfColor _gold = PdfColor.fromInt(0xFFFFC850);
  static const PdfColor _text = PdfColor.fromInt(0xFFE8E8EC);
  static const PdfColor _muted = PdfColor.fromInt(0xFF8A8A94);

  @override
  Future<bool> exportMonth(PdfExportRequest request) async {
    final pw.Document document = await buildDocument(request);
    final Uint8List bytes = await document.save();
    // Kullanıcı paylaşımı iptal ettiğinde Vite `exportEntries` `false`
    // döndürür; takvim modalı hata göstermez ve açık kalır.
    return _sharing.share(bytes, request.fileName);
  }

  /// Saf belge üretimi; testlerde bayt doğrulaması için kullanılabilir.
  Future<pw.Document> buildDocument(PdfExportRequest request) async {
    final pw.Font body = await _loadFont();
    final pw.Font bold = await _loadFont();
    final List<String> keys = request.entries.keys.toList()..sort();

    final pw.Document document = pw.Document(
      title: 'Memoria Journal',
      author: AppConstants.appName,
      subject: request.monthPrefix,
    );
    document.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          theme: pw.ThemeData.withFont(base: body, bold: bold),
          margin: const pw.EdgeInsets.all(10 * PdfPageFormat.mm),
          buildBackground: (pw.Context context) =>
              pw.FullPage(ignoreMargins: true, child: pw.Container(color: _bg)),
        ),
        build: (pw.Context context) => <pw.Widget>[
          pw.Container(
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _gold, width: 2.5),
              ),
            ),
            padding: const pw.EdgeInsets.only(bottom: 12),
            margin: const pw.EdgeInsets.only(bottom: 24),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: <pw.Widget>[
                pw.Text(
                  'Memoria Journal',
                  style: pw.TextStyle(font: bold, fontSize: 24, color: _gold),
                ),
                pw.Text(
                  request.backupNotesLabel,
                  style: pw.TextStyle(font: body, fontSize: 11, color: _muted),
                ),
              ],
            ),
          ),
          for (final String key in keys.reversed)
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 28),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: <pw.Widget>[
                  pw.Text(
                    request.dayHeading(key),
                    style: pw.TextStyle(font: bold, fontSize: 15, color: _gold),
                  ),
                  pw.SizedBox(height: 12),
                  ...request.entries[key]!.map(
                    (JournalEntry entry) => _entryCard(entry, body, bold),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    return document;
  }

  pw.Widget _entryCard(JournalEntry entry, pw.Font body, pw.Font bold) {
    final Uint8List? imageBytes = _decodeImage(entry.image);
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: const pw.BoxDecoration(
        color: _surface,
        border: pw.Border(left: pw.BorderSide(color: _gold, width: 2.5)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(
            entry.time,
            style: pw.TextStyle(font: bold, fontSize: 11, color: _gold),
          ),
          pw.SizedBox(width: 12),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                pw.Text(
                  entry.text,
                  style: pw.TextStyle(font: body, fontSize: 13, color: _text),
                ),
                if (imageBytes != null)
                  pw.Container(
                    margin: const pw.EdgeInsets.only(top: 8),
                    height: 130,
                    child: pw.Image(
                      pw.MemoryImage(imageBytes),
                      fit: pw.BoxFit.cover,
                    ),
                  ),
                if (entry.mood != null && entry.mood!.isNotEmpty)
                  pw.Text(
                    entry.mood!,
                    style: pw.TextStyle(font: body, fontSize: 13, color: _text),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Uint8List? _decodeImage(String? image) {
    if (image == null) return null;
    final int comma = image.indexOf(',');
    if (!image.startsWith('data:image/') || comma < 0) return null;
    try {
      return base64Decode(
        image.substring(comma + 1).replaceAll(RegExp(r'\s+'), ''),
      );
    } on FormatException {
      return null;
    }
  }

  Future<pw.Font> _loadFont() async {
    try {
      final ByteData data = await _fontLoader(fontAsset);
      return pw.Font.ttf(data);
    } on Object {
      // Paketlenmemiş font: PDF yine de okunabilir kalır.
      return pw.Font.helvetica();
    }
  }
}
