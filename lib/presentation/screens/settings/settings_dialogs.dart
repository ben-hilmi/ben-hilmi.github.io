part of 'settings_components.dart';

/// Onay diyaloğu.
class SettingsConfirmDialog extends StatelessWidget {
  const SettingsConfirmDialog({
    super.key,
    required this.tokens,
    required this.title,
    this.body,
    required this.confirmLabel,
    required this.cancelLabel,
    this.confirmKey,
  });

  final ThemeTokens tokens;
  final String title;
  final String? body;
  final String confirmLabel;
  final String cancelLabel;
  final Key? confirmKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            color: tokens.extras.modalText,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (body != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            body!,
            style: TextStyle(
              color: tokens.extras.modalSubtext,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(cancelLabel),
            ),
            const SizedBox(width: 4),
            FilledButton(
              key: confirmKey,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        ),
      ],
    );
  }
}

/// PIN alma diyaloğu.
class SettingsPinPromptDialog extends StatefulWidget {
  const SettingsPinPromptDialog({
    super.key,
    required this.tokens,
    required this.title,
    required this.hint,
    required this.cancelLabel,
    required this.saveLabel,
  });

  final ThemeTokens tokens;
  final String title;
  final String hint;
  final String cancelLabel;
  final String saveLabel;

  @override
  State<SettingsPinPromptDialog> createState() =>
      _SettingsPinPromptDialogState();
}

class _SettingsPinPromptDialogState extends State<SettingsPinPromptDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _valid = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final String value = _controller.text.trim();
    if (RegExp(r'^\d{4,8}$').hasMatch(value)) {
      Navigator.of(context).pop<String>(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens t = widget.tokens;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          widget.title,
          style: TextStyle(
            color: t.extras.modalText,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('security_pin_input'),
          controller: _controller,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(8),
          ],
          onChanged: (String value) {
            final bool valid = RegExp(r'^\d{4,8}$').hasMatch(value.trim());
            if (valid != _valid) setState(() => _valid = valid);
          },
          onSubmitted: (_) => _submit(),
          style: TextStyle(color: t.extras.modalInputText),
          cursorColor: t.highlight,
          decoration: InputDecoration(
            labelText: widget.hint,
            filled: true,
            fillColor: t.extras.modalInputBg,
            labelStyle: TextStyle(color: t.extras.modalSubtext),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: t.extras.modalInputBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(
                color: t.highlight,
                width: MemoriaGeometry.focusBorderWidth,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(widget.cancelLabel),
            ),
            const SizedBox(width: 4),
            FilledButton(
              key: const Key('security_pin_save'),
              onPressed: _valid ? _submit : null,
              child: Text(widget.saveLabel),
            ),
          ],
        ),
      ],
    );
  }
}

/// Zaman aşımı seçim diyaloğu.
class SettingsOptionsDialog extends StatelessWidget {
  const SettingsOptionsDialog({
    super.key,
    required this.tokens,
    required this.title,
    required this.current,
    required this.options,
  });

  final ThemeTokens tokens;
  final String title;
  final int current;
  final Map<int, String> options;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            color: tokens.extras.modalText,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        for (final MapEntry<int, String> option in options.entries)
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => Navigator.of(context).pop<int>(option.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 4,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        option.value,
                        style: TextStyle(
                          color: tokens.extras.modalText,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (option.key == current)
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: tokens.highlight,
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
