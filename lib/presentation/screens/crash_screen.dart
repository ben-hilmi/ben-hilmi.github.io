import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/error/global_error_handler.dart';
import '../../core/i18n/app_strings.dart';

/// PRD v3 §14 — çöküş ekranı (6 dilde).
///
/// Reklam, PIN veya migrasyon ekranı açılmaz; yalnızca hata detayı kopyalama
/// ve Güvenli Mod seçenekleri sunulur.
class CrashScreen extends StatefulWidget {
  const CrashScreen({
    super.key,
    required this.report,
    required this.language,
    required this.onSafeMode,
    this.onBack,
  });

  final CrashReport report;
  final String language;
  final VoidCallback onSafeMode;
  final VoidCallback? onBack;

  @override
  State<CrashScreen> createState() => _CrashScreenState();
}

class _CrashScreenState extends State<CrashScreen> {
  bool _copied = false;
  bool _detailsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final AppStrings s = AppStrings(widget.language);
    return Scaffold(
      key: const Key('crash_screen'),
      backgroundColor: const Color(0xFF121218),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Icon(Icons.error_outline,
                    size: 56, color: Color(0xFFFFC850)),
                const SizedBox(height: 16),
                Text(
                  s.crashTitle,
                  key: const Key('crash_title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.report.message,
                  key: const Key('crash_message'),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 20),
                ExpansionTile(
                  key: const Key('crash_details_tile'),
                  initiallyExpanded: _detailsExpanded,
                  onExpansionChanged: (bool expanded) =>
                      setState(() => _detailsExpanded = expanded),
                  iconColor: const Color(0xFFFFC850),
                  collapsedIconColor: Colors.white54,
                  title: Text(
                    s.copyDetails,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  children: <Widget>[
                    Text(
                      widget.report.detailsText,
                      key: const Key('crash_details'),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontFamily: 'monospace',
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
                if (_copied)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      s.copied,
                      key: const Key('crash_copied'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFFFC850),
                        fontSize: 12,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  key: const Key('crash_copy'),
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: widget.report.detailsText),
                    );
                    if (mounted) setState(() => _copied = true);
                  },
                  icon: const Icon(Icons.copy),
                  label: Text(s.copyDetails),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  key: const Key('crash_safe_mode'),
                  onPressed: widget.onSafeMode,
                  icon: const Icon(Icons.healing_outlined),
                  label: Text(s.startSafeMode),
                ),
                if (widget.onBack != null) ...<Widget>[
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('crash_back'),
                    onPressed: widget.onBack,
                    child: Text(s.backToApp),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
