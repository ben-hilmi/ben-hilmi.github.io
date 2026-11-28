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
  String? _error;

  @override
  void initState() {
    super.initState();
    _iap = context.read<IapRepository>();
    _error = _iap.lastError;
    _errorSubscription = _iap.errors.listen((String error) {
      if (mounted) setState(() => _error = error);
    });
  }

  @override
  void dispose() {
    unawaited(_errorSubscription?.cancel());
    super.dispose();
  }

  /// Butonlar açık kalır; yeni denemede eski uyarı kaldırılır.
  void _clearError() {
    if (_error != null && mounted) setState(() => _error = null);
  }

  void _buy(String sku) {
    _clearError();
    unawaited(_iap.buy(sku));
  }

  void _restore() {
    _clearError();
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
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: <Widget>[
                    Icon(
                      _error == iapStoreUnavailable
                          ? Icons.cloud_off_outlined
                          : Icons.error_outline,
                      size: 15,
                      color: tokens.danger,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _error == iapStoreUnavailable
                            ? strings.storeUnavailable
                            : strings.purchaseFailed,
                        key: Key(
                          _error == iapStoreUnavailable
                              ? 'iap_store_unavailable'
                              : 'iap_error',
                        ),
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
              _PremiumProductCard(
                key: Key('premium_card_$sku'),
                sku: sku,
                tokens: tokens,
                title: sku == AdConstants.sageSku
                    ? strings.themeLabel('sage')
                    : strings.themeLabel('blossom'),
                benefits: <String>[
                  strings.premiumBenefitPermanent,
                  strings.premiumBenefitThemes,
                ],
                price: _iap.productPrices[sku],
                purchased: purchased.contains(sku),
                buyLabel: strings.buy,
                purchasedLabel: strings.purchased,
                onBuy: () => _buy(sku),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('iap_restore_section'),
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

/// Fiyat ve faydaları görünür kılan premium ürün kartı.
///
/// Mağaza fiyatı yoksa fiyat rozeti gizlenir; butun akış çalışmaya devam
/// eder. Satın alınan SKU'lar için onay rozeti gösterilir.
class _PremiumProductCard extends StatelessWidget {
  const _PremiumProductCard({
    super.key,
    required this.sku,
    required this.tokens,
    required this.title,
    required this.benefits,
    required this.price,
    required this.purchased,
    required this.buyLabel,
    required this.purchasedLabel,
    required this.onBuy,
  });

  final String sku;
  final ThemeTokens tokens;
  final String title;
  final List<String> benefits;
  final String? price;
  final bool purchased;
  final String buyLabel;
  final String purchasedLabel;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final double radius = MemoriaGeometry.modalRadiusCompact * .7;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.cardBg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: tokens.extras.cardHeaderBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.workspace_premium_outlined,
                size: 16,
                color: tokens.highlight,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: tokens.entryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (price != null && price!.isNotEmpty && !purchased)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.highlight.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(radius * .6),
                  ),
                  child: Text(
                    price!,
                    key: Key('premium_price_$sku'),
                    style: TextStyle(
                      color: tokens.highlight,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (final String benefit in benefits)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.check_circle_outline,
                    size: 14,
                    color: tokens.highlight,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      benefit,
                      style: TextStyle(
                        color: tokens.secondaryText,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: purchased
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.check_circle,
                        size: 16,
                        color: tokens.highlight,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        purchasedLabel,
                        style: TextStyle(color: tokens.highlight, fontSize: 12),
                      ),
                    ],
                  )
                : SizedBox(
                    height: MemoriaGeometry.minimumTouchTarget,
                    child: TextButton(
                      key: Key('buy_button_$sku'),
                      onPressed: onBuy,
                      child: Text(
                        buyLabel,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
