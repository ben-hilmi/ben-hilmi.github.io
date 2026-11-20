import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/error/global_error_handler.dart';

void main() {
  test('CrashReport hata ve yığın izini taşır', () {
    final CrashReport report = CrashReport.fromError(
      StateError('boom'),
      StackTrace.fromString('at test.dart:1'),
    );
    expect(report.message, contains('boom'));
    expect(report.stack, contains('test.dart'));
    expect(report.detailsText, contains('Memoria Card'));
    expect(report.detailsText, contains('boom'));
  });

  test('FlutterErrorDetails rapora çevrilir', () {
    final CrashReport report = CrashReport.from(
      FlutterErrorDetails(
        exception: StateError('build failed'),
        stack: StackTrace.fromString('at widget.dart:2'),
      ),
    );
    expect(report.message, contains('build failed'));
    expect(report.stack, contains('widget.dart'));
  });

  test('CrashReporter raporlar ve temizler', () {
    final CrashReporter reporter = CrashReporter();
    expect(reporter.hasCrash, isFalse);

    reporter.reportError(StateError('x'), null);
    expect(reporter.hasCrash, isTrue);
    expect(reporter.current.value!.message, contains('x'));

    reporter.clear();
    expect(reporter.hasCrash, isFalse);
    reporter.dispose();
  });
}
