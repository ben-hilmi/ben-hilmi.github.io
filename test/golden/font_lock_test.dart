import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// Golden piksellerini sessizce değiştirebilecek font swap'lerini engeller.
void main() {
  const Map<String, String> expectedHashes = <String, String>{
    'assets/fonts/Outfit-Variable.ttf':
        'fc7287273e66929776e2ba54f144fe699080bec29f61bf649d70d871468aeade',
    'assets/fonts/MaterialSymbolsRounded-Navigation.ttf':
        '903349cb904ba850d797c55888a3889b750da45a6116dfa9f2abf8f6994ffda7',
  };

  test('golden fontları beklenen SHA-256 değerlerinde', () {
    for (final MapEntry<String, String> entry in expectedHashes.entries) {
      final File file = File(entry.key);
      expect(file.existsSync(), isTrue, reason: entry.key);
      final String actual = sha256.convert(file.readAsBytesSync()).toString();
      expect(actual, entry.value, reason: entry.key);
    }
  });
}
