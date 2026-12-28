import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../wallpaper/service.dart' show isAndroidDevice;

/// Google's official TEST banner unit. Replace with your own ad unit ID
/// from AdMob before publishing (and the app ID in the plugin's AndroidManifest).
const bannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111';

/// Asks for ad consent where the law requires it (EU, UK), then starts ads.
/// Only family-friendly (G-rated) ads are requested. Also block categories
/// such as gambling, alcohol and dating in the AdMob website (Blocking controls).
Future<void> setUpAds() async {
  if (!isAndroidDevice) return;
  try {
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired((_) {}),
      (_) {},
    );
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(maxAdContentRating: MaxAdContentRating.g),
    );
    await MobileAds.instance.initialize();
  } catch (_) {}
}

/// A small banner for free users. Shows nothing for Premium users or if no ad loads.
class AdBanner extends StatefulWidget {
  final bool show;
  const AdBanner({super.key, required this.show});

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (widget.show) _load();
  }

  @override
  void didUpdateWidget(AdBanner old) {
    super.didUpdateWidget(old);
    if (widget.show && _ad == null) _load();
    if (!widget.show && _ad != null) _clear();
  }

  void _load() {
    if (!isAndroidDevice) return;
    _ad = BannerAd(
      adUnitId: bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) {
            setState(() {
              _ad = null;
              _loaded = false;
            });
          }
        },
      ),
    )..load();
  }

  void _clear() {
    _ad?.dispose();
    _ad = null;
    _loaded = false;
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!widget.show || !_loaded || ad == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      bottom: false,
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
