import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/models/journal_entry.dart';
import 'package:memoria_flutter/domain/services/pdf_export_service.dart';

class _FakeSharing implements PdfSharing {
  Uint8List? bytes;
  String? fileName;

  @override
  Future<bool> share(Uint8List bytes, String fileName) async {
    this.bytes = bytes;
    this.fileName = fileName;
    return true;
  }
}

Future<ByteData> _loadFont(String asset) async =>
    ByteData.sublistView(await File(asset).readAsBytes());

void main() {
  final DateTime today = DateTime(2026, 11, 20);
  final JournalEntries entries = <String, List<JournalEntry>>{
    '2026-11-19': <JournalEntry>[
      const JournalEntry(id: '1', time: '09:30', text: 'İlk not'),
    ],
    '2026-11-02': <JournalEntry>[
      const JournalEntry(id: '2', time: '18:05', text: 'İkinci not'),
    ],
    '2026-10-31': <JournalEntry>[
      const JournalEntry(id: '3', time: '23:00', text: 'Diğer ay'),
    ],
    '2026-11-25': const <JournalEntry>[],
  };

  group('PdfExportRequest', () {
    test('yalnızca görüntülenen ayın dolu günlerini alır', () {
      final PdfExportRequest request = PdfExportRequest.month(
        entries: entries,
        monthPrefix: '2026-11-',
        language: 'tr',
        today: today,
      );

      expect(request.entries.keys.toList(), <String>[
        '2026-11-19',
        '2026-11-02',
      ]);
      expect(request.fileName, 'memoria_notlar_2026-11_20261120.pdf');
    });

    test('gün başlığı dil kurallarına uyar', () {
      expect(
        PdfExportRequest.month(
          entries: entries,
          monthPrefix: '2026-11-',
          language: 'en',
          today: today,
        ).dayHeading('2026-11-19'),
        contains('November 19, 2026'),
      );
      expect(
        PdfExportRequest.month(
          entries: entries,
          monthPrefix: '2026-11-',
          language: 'ja',
          today: today,
        ).dayHeading('2026-11-19'),
        contains('2026年 11月 19日'),
      );
    });
  });

  test('servis PDF baytlarını ve dosya adını paylaşır', () async {
    final _FakeSharing sharing = _FakeSharing();
    final PrintingPdfExportService service = PrintingPdfExportService(
      sharing: sharing,
      fontLoader: _loadFont,
    );
    final PdfExportRequest request = PdfExportRequest.month(
      entries: entries,
      monthPrefix: '2026-11-',
      language: 'tr',
      today: today,
    );

    final bool exported = await service.exportMonth(request);

    expect(exported, isTrue);
    expect(sharing.bytes, isNotNull);
    expect(String.fromCharCodes(sharing.bytes!.take(4)), '%PDF');
    expect(sharing.fileName, request.fileName);
  });

  test('kullanıcı paylaşımı iptal ederse sessizce false döner', () async {
    final PrintingPdfExportService service = PrintingPdfExportService(
      sharing: _CancelledSharing(),
      fontLoader: _loadFont,
    );

    expect(
      await service.exportMonth(
        PdfExportRequest.month(
          entries: entries,
          monthPrefix: '2026-11-',
          language: 'tr',
          today: today,
        ),
      ),
      isFalse,
    );
  });
}

class _CancelledSharing implements PdfSharing {
  @override
  Future<bool> share(Uint8List bytes, String fileName) async => false;
}
