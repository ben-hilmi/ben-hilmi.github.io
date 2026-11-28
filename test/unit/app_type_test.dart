import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:memoria_flutter/core/constants/app_type.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';

void main() {
  test('tipografi ölçeği 7 kademe, tam sayı ve en az 10px', () {
    final List<TextStyle> steps = <TextStyle>[
      AppType.overline,
      AppType.caption,
      AppType.label,
      AppType.body,
      AppType.heading,
      AppType.title,
      AppType.display,
    ];
    final List<double> sizes = <double>[
      for (final TextStyle style in steps) style.fontSize!,
    ];
    expect(sizes, <double>[10, 11, 13, 15, 17, 20, 26]);
    for (final double size in sizes) {
      expect(size, size.roundToDouble());
      expect(size, greaterThanOrEqualTo(10));
    }
  });

  test('tüm temaların varsayılan metin stilleri AppType ölçeğini kullanır', () {
    final Map<String, double?> expected = <String, double?>{
      'displayLarge': AppType.display.fontSize,
      'displayMedium': AppType.display.fontSize,
      'displaySmall': AppType.display.fontSize,
      'headlineLarge': AppType.display.fontSize,
      'headlineMedium': AppType.title.fontSize,
      'headlineSmall': AppType.title.fontSize,
      'titleLarge': AppType.title.fontSize,
      'titleMedium': AppType.heading.fontSize,
      'titleSmall': AppType.heading.fontSize,
      'bodyLarge': AppType.body.fontSize,
      'bodyMedium': AppType.body.fontSize,
      'bodySmall': AppType.caption.fontSize,
      'labelLarge': AppType.label.fontSize,
      'labelMedium': AppType.label.fontSize,
      'labelSmall': AppType.caption.fontSize,
    };
    for (final ThemeTokens tokens in AppThemes.all) {
      final TextTheme theme = tokens.toThemeData().textTheme;
      for (final MapEntry<String, double?> entry in expected.entries) {
        final TextStyle? style = switch (entry.key) {
          'displayLarge' => theme.displayLarge,
          'displayMedium' => theme.displayMedium,
          'displaySmall' => theme.displaySmall,
          'headlineLarge' => theme.headlineLarge,
          'headlineMedium' => theme.headlineMedium,
          'headlineSmall' => theme.headlineSmall,
          'titleLarge' => theme.titleLarge,
          'titleMedium' => theme.titleMedium,
          'titleSmall' => theme.titleSmall,
          'bodyLarge' => theme.bodyLarge,
          'bodyMedium' => theme.bodyMedium,
          'bodySmall' => theme.bodySmall,
          'labelLarge' => theme.labelLarge,
          'labelMedium' => theme.labelMedium,
          'labelSmall' => theme.labelSmall,
          _ => null,
        };
        expect(
          style?.fontSize,
          entry.value,
          reason: '${tokens.id}/${entry.key}',
        );
      }
    }
  });

  test('lib içinde 8/9px veya kesirli fontSize literalı kalmaz', () {
    final RegExp forbidden = RegExp(
      r'fontSize:\s*(?:8|9)(?:\.0)?\b|fontSize:\s*\d+\.\d+',
    );
    final List<String> violations = <String>[];
    for (final FileSystemEntity entity in Directory(
      'lib',
    ).listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final List<String> lines = entity.readAsStringSync().split('\n');
      for (int i = 0; i < lines.length; i++) {
        if (forbidden.hasMatch(lines[i])) {
          violations.add('${entity.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
