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
  });
}
