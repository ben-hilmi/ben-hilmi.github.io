import 'dart:io';

/// Ratchet eşiği: son ölçüm %79,34 (9621/12126 satır), eşik %79.
///
/// Kırılgan tam %80 yuvarlamasından kaçınılır. Eşik yalnızca ölçüm arttığında
/// yükseltilir; asla düşürülmez. CI ve dokümanlar `--min` geçirmediği için bu
/// sabit tek doğruluk kaynağıdır.
const double kDefaultMinimumCoverage = 79.0;

/// LCOV dosyasındaki toplam satır ve kapsanan satır sayısı.
class CoverageSummary {
  const CoverageSummary({required this.found, required this.hit});

  final int found;
  final int hit;

  double get percent => found == 0 ? 0.0 : (hit * 100.0) / found;

  @override
  String toString() => '$hit/$found lines (${percent.toStringAsFixed(2)}%)';
}

/// LCOV içeriğinden yalnızca `LF` ve `LH` kayıtlarını toplar.
///
/// Diğer kayıtlar (SF, DA, BRDA, end_of_record ...) bilinçli olarak yoksayılır;
/// amaç yalnızca global satır kapsamını doğrulamaktır.
CoverageSummary parseLcov(String contents) {
  int found = 0;
  int hit = 0;
  for (final String rawLine in contents.split(RegExp(r'\r?\n'))) {
    final String line = rawLine.trim();
    if (line.startsWith('LF:')) {
      final int? value = int.tryParse(line.substring(3).trim());
      if (value != null && value >= 0) found += value;
    } else if (line.startsWith('LH:')) {
      final int? value = int.tryParse(line.substring(3).trim());
      if (value != null && value >= 0) hit += value;
    }
  }
  return CoverageSummary(found: found, hit: hit);
}

/// Eşik dahil olarak geçer. Boş ölçüm asla geçmez.
bool meetsMinimum(CoverageSummary summary, double minimum) =>
    summary.found > 0 && summary.percent >= minimum;

void _printUsage() {
  stderr.writeln(
    'Usage: dart run tools/check_coverage.dart <lcov.info> [--min <percent>]',
  );
}

int _run(List<String> args) {
  String path = 'coverage/lcov.info';
  double minimum = kDefaultMinimumCoverage;

  for (int i = 0; i < args.length; i++) {
    final String arg = args[i];
    if (arg == '--min') {
      if (i + 1 >= args.length) {
        stderr.writeln('Missing value for --min.');
        _printUsage();
        return 64;
      }
      minimum = double.tryParse(args[++i]) ?? double.nan;
    } else if (arg.startsWith('--min=')) {
      minimum = double.tryParse(arg.substring(6)) ?? double.nan;
    } else if (arg.startsWith('--')) {
      stderr.writeln('Unknown option: $arg');
      _printUsage();
      return 64;
    } else {
      path = arg;
    }
  }

  if (minimum.isNaN || minimum < 0 || minimum > 100) {
    stderr.writeln('Coverage minimum must be a number between 0 and 100.');
    return 64;
  }

  final File file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('Coverage file not found: $path');
    stderr.writeln('Run `flutter test --coverage` first.');
    return 66;
  }

  final CoverageSummary summary = parseLcov(file.readAsStringSync());
  stdout.writeln('Coverage: $summary');
  if (summary.found == 0) {
    stderr.writeln('No LF/LH records found in $path.');
    return 65;
  }
  if (!meetsMinimum(summary, minimum)) {
    stderr.writeln(
      'Coverage gate failed: ${summary.percent.toStringAsFixed(2)}% '
      '< ${minimum.toStringAsFixed(2)}%.',
    );
    return 1;
  }
  stdout.writeln(
    'Coverage gate passed (minimum ${minimum.toStringAsFixed(2)}%).',
  );
  return 0;
}

Future<void> main(List<String> args) async {
  exitCode = _run(args);
}
