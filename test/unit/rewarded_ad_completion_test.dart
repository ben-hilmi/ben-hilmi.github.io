import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/data/repositories/admob/rewarded_ad_completion.dart';

void main() {
  test('ödül önce gelirse true', () async {
    final RewardedAdCompletion completion = RewardedAdCompletion(
      grace: const Duration(milliseconds: 40),
    );
    addTearDown(completion.dispose);

    completion.earned();
    completion.dismissed();

    expect(await completion.future, isTrue);
  });

  test('dismiss önce gelse de geciken ödül kazanır', () async {
    final RewardedAdCompletion completion = RewardedAdCompletion(
      grace: const Duration(milliseconds: 120),
    );
    addTearDown(completion.dispose);

    completion.dismissed();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    completion.earned();

    expect(await completion.future, isTrue);
  });

  test('ödül gelmezse tolerans sonunda false', () async {
    final RewardedAdCompletion completion = RewardedAdCompletion(
      grace: const Duration(milliseconds: 20),
    );
    addTearDown(completion.dispose);

    completion.dismissed();

    expect(
      await completion.future.timeout(const Duration(seconds: 1)),
      isFalse,
    );
  });

  test('gösterim hatası hemen false ve geç ödül sonucu değiştirmez', () async {
    final RewardedAdCompletion completion = RewardedAdCompletion(
      grace: const Duration(milliseconds: 40),
    );
    addTearDown(completion.dispose);

    completion.failed();
    completion.earned();

    expect(await completion.future, isFalse);
  });
}
