import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/app_constants.dart';
import 'package:memoria_flutter/core/constants/theme_tokens.dart';

import 'golden_helpers.dart';

void main() {
  testWidgets('6 tema golden görüntüsü v120 tokenlarıyla birebir',
      (WidgetTester tester) async {
    expect(AppThemes.all, hasLength(AppConstants.themeIds.length));

    for (final ThemeTokens tokens in AppThemes.all) {
      expect(
          tokens.id, AppConstants.themeIds.contains(tokens.id) ? tokens.id : '',
          reason: 'Bilinmeyen tema id: ${tokens.id}');
      await pumpGolden(
        tester,
        themedShowcase(tokens),
        tokens: tokens,
      );
      await expectLater(
        find.byKey(const Key('golden_showcase')),
        matchesGoldenFile('theme_${tokens.id}.png'),
      );
    }
  });
}
