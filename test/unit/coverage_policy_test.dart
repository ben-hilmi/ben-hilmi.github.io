import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/check_coverage.dart';

void main() {
  group('coverage gate', () {
    test('LCOV LF/LH kayıtlarını toplar, diğer kayıtları yoksayar', () {
      const String lcov = '''
SF:lib/example.dart
DA:1,1
DA:2,0
LF:10
LH:7
end_of_record
SF:lib/other.dart
LF:5
LH:2
end_of_record
''';

      final CoverageSummary summary = parseLcov(lcov);

      expect(summary.found, 15);
      expect(summary.hit, 9);
      expect(summary.percent, closeTo(60.0, 0.001));
    });

    test('boş ölçüm geçmez', () {
      final CoverageSummary summary = parseLcov('TN:\nend_of_record\n');

      expect(summary.found, 0);
      expect(summary.hit, 0);
      expect(summary.percent, 0.0);
      expect(meetsMinimum(summary, 0), isFalse);
    });

    test('eşik dahil olarak uygulanır', () {
      expect(
        meetsMinimum(const CoverageSummary(found: 100, hit: 76), 76),
        isTrue,
      );
      expect(
        meetsMinimum(const CoverageSummary(found: 100, hit: 75), 76),
        isFalse,
      );
    });

    test('ratchet tabanı önceki %76 seviyesinin üzerindedir', () {
      expect(kDefaultMinimumCoverage, greaterThan(76.0));
      expect(kDefaultMinimumCoverage, lessThanOrEqualTo(100.0));
    });
  });

  group('kalite kapıları tutarlılığı', () {
    final String workflow = File('.github/workflows/quality-gates.yml')
        .readAsStringSync();
    final String docs = File('docs/quality-gates.md').readAsStringSync();

    test('CI ve doküman aynı biçim komutunu kullanır', () {
      const String command = 'dart format --set-exit-if-changed lib test tools';
      expect(workflow, contains(command));
      expect(docs, contains(command));
    });

    test('CI ve doküman eşiği araç varsayılanına devreder', () {
      const String command =
          'dart run tools/check_coverage.dart coverage/lcov.info';
      expect(workflow, contains(command));
      expect(docs, contains(command));
      expect(
        workflow,
        isNot(contains('check_coverage.dart coverage/lcov.info --min')),
      );
      expect(
        docs,
        isNot(contains('check_coverage.dart coverage/lcov.info --min')),
      );
    });
  });
}
