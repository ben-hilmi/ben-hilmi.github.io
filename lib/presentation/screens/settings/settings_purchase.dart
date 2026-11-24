part of 'settings_components.dart';

/// Uygulama içi satın alma bölümü.
class SettingsPurchaseSection extends StatefulWidget {
  const SettingsPurchaseSection({
    super.key,
    required this.tokens,
    required this.strings,
    this.themeId,
    this.onWatchReward,
  });

  final ThemeTokens tokens;
  final AppStrings strings;
  final String? themeId;
  final VoidCallback? onWatchReward;

  @override
  State<SettingsPurchaseSection> createState() =>
      _SettingsPurchaseSectionState();
}

class _SettingsPurchaseSectionState extends State<SettingsPurchaseSection> {
  late final IapRepository _iap;
  StreamSubscription<String>? _errorSubscription;
  bool _storeUnavailable = false;

  @override
  void initState() {
    super.initState();
    _iap = context.read<IapRepository>();
    _storeUnavailable = _iap.lastError == iapStoreUnavailable;
    _errorSubscription = _iap.errors.listen((String error) {
      if (error == iapStoreUnavailable && mounted) {
        setState(() => _storeUnavailable = true);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_errorSubscription?.cancel());
    super.dispose();
  }

  /// Butonlar açık kalır; yeni denemede eski uyarı kaldırılır.
  void _clearStoreUnavailable() {
    if (_storeUnavailable && mounted) {
      setState(() => _storeUnavailable = false);
    }
  }

  void _buy(String sku) {
    _clearStoreUnavailable();
    unawaited(_iap.buy(sku));
  }

  void _restore() {
    _clearStoreUnavailable();
    unawaited(_iap.restore());
  }

  @override
  Widget build(BuildContext context) {
    final ThemeTokens tokens = widget.tokens;
    final AppStrings strings = widget.strings;
    final String? themeId = widget.themeId;
    final VoidCallback? onWatchReward = widget.onWatchReward;

    return StreamBuilder<Set<String>>(
      stream: _iap.purchased,
      initialData: _iap.purchasedSkus,
      builder: (BuildContext context, AsyncSnapshot<Set<String>> snapshot) {
        final Set<String> purchased = snapshot.data ?? <String>{};
        return Column(
          children: <Widget>[
            if (onWatchReward != null)
              TextButton.icon(
                key: const Key('reward_unlock'),
                onPressed: onWatchReward,
                icon: const Icon(Icons.play_circle_outline),
                label: Text(strings.watchReward),
              ),
            if (_storeUnavailable)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.cloud_off_outlined,
                      size: 15,
                      color: tokens.danger,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        strings.storeUnavailable,
                        key: const Key('iap_store_unavailable'),
                        style: TextStyle(color: tokens.danger, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            for (final String sku in AdConstants.premiumSkus.where(
              (String sku) =>
                  themeId == null || AdConstants.themeIdForSku(sku) == themeId,
            ))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.workspace_premium_outlined,
                      size: 15,
                      color: tokens.secondaryText,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        sku == AdConstants.sageSku
                            ? strings.themeLabel('sage')
                            : strings.themeLabel('blossom'),
                        style: TextStyle(
                          color: tokens.entryText,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    if (purchased.contains(sku))
                      Icon(
                        Icons.check_circle,
                        size: 16,
                        color: tokens.highlight,
                      )
                    else
                      TextButton(
                        key: Key('buy_button_$sku'),
                        onPressed: () => _buy(sku),
                        child: Text(
                          strings.buy,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('iap_restore'),
                onPressed: _restore,
                icon: Icon(
                  Icons.restore_rounded,
                  size: 15,
                  color: tokens.highlight,
                ),
                label: Text(
                  strings.restorePurchases,
                  style: TextStyle(fontSize: 12, color: tokens.highlight),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
