import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:memoria_flutter/core/constants/theme_tokens.dart';
import 'package:memoria_flutter/presentation/modals/app_dialog.dart';
import 'package:memoria_flutter/presentation/screens/settings/settings_components.dart';

Widget _dialogHost<T>({
  required Future<T?> Function(BuildContext context) show,
  required void Function(T? result) onResult,
}) {
  return MaterialApp(
    home: Builder(
      builder: (BuildContext context) => TextButton(
        key: const Key('open_dialog'),
        onPressed: () async => onResult(await show(context)),
        child: const Text('Aç'),
      ),
    ),
  );
}

void main() {
  final ThemeTokens tokens = AppThemes.midnight;

  testWidgets('onay diyaloğu evet/hayır sonucunu döndürür', (
    WidgetTester tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      _dialogHost<bool>(
        show: (BuildContext context) => showMemoriaDialog<bool>(
          context: context,
          tokens: tokens,
          builder: (_) => SettingsConfirmDialog(
            tokens: tokens,
            title: 'Kalıcı olarak silinsin mi?',
            body: 'Bu işlem geri alınamaz.',
            confirmLabel: 'Sil',
            cancelLabel: 'Vazgeç',
            confirmKey: const Key('confirm_yes'),
          ),
        ),
        onResult: (bool? value) => result = value,
      ),
    );
    await tester.tap(find.byKey(const Key('open_dialog')));
    await tester.pumpAndSettle();

    expect(find.text('Bu işlem geri alınamaz.'), findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(result, isFalse);

    await tester.tap(find.byKey(const Key('open_dialog')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_yes')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('PIN diyaloğu yalnızca 4-8 haneli değeri kaydeder', (
    WidgetTester tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      _dialogHost<String>(
        show: (BuildContext context) => showMemoriaDialog<String>(
          context: context,
          tokens: tokens,
          builder: (_) => SettingsPinPromptDialog(
            tokens: tokens,
            title: 'PIN belirle',
            hint: '4-8 hane',
            cancelLabel: 'Vazgeç',
            saveLabel: 'Kaydet',
          ),
        ),
        onResult: (String? value) => result = value,
      ),
    );
    await tester.tap(find.byKey(const Key('open_dialog')));
    await tester.pumpAndSettle();

    FilledButton save() =>
        tester.widget<FilledButton>(find.byKey(const Key('security_pin_save')));
    expect(save().onPressed, isNull);

    await tester.enterText(find.byKey(const Key('security_pin_input')), '12');
    await tester.pump();
    expect(save().onPressed, isNull);

    await tester.enterText(find.byKey(const Key('security_pin_input')), '12a4');
    await tester.pump();
    expect(save().onPressed, isNull); // harf süzülür, 3 hane kalır

    await tester.enterText(find.byKey(const Key('security_pin_input')), '1234');
    await tester.pump();
    expect(save().onPressed, isNotNull);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(result, '1234');
  });

  testWidgets(
    'seçenek diyaloğu mevcut seçeneği işaretler ve yeni değer döner',
    (WidgetTester tester) async {
      int? result;
      await tester.pumpWidget(
        _dialogHost<int>(
          show: (BuildContext context) => showMemoriaDialog<int>(
            context: context,
            tokens: tokens,
            builder: (_) => SettingsOptionsDialog(
              tokens: tokens,
              title: 'Kilitleme süresi',
              current: 5,
              options: <int, String>{1: '1 dakika', 5: '5 dakika'},
            ),
          ),
          onResult: (int? value) => result = value,
        ),
      );
      await tester.tap(find.byKey(const Key('open_dialog')));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('1 dakika'));
      await tester.pumpAndSettle();
      expect(result, 1);
    },
  );
}
