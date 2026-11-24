import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../../domain/entities/ad_native.dart';

/// `google_mobile_ads.NativeAd` örneğini widget katmanından gizler.
///
/// Önbellek repository'de tutulur; yuvadan çıkartmak widget'ın işidir.
class GoogleNativeAdView implements AdNativeView {
  const GoogleNativeAdView(this.ad, this.slotId);

  final NativeAd ad;
  final String slotId;

  @override
  Widget build({Key? key, required double width, required double height}) =>
      SizedBox(
        key: key,
        width: width,
        height: height,
        child: AdWidget(ad: ad),
      );

  @override
  void dispose() {
    // Önbellek repository'de tutulur; yuvadan çıkartmak widget'ın işidir.
  }
}
