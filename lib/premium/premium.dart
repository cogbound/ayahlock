import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../wallpaper/service.dart' show isAndroidDevice;

/// Product IDs to create in Google Play Console (Monetize → Products):
/// two subscriptions and one one-time product.
const premiumMonthly = 'premium_monthly';
const premiumYearly = 'premium_yearly';
const premiumLifetime = 'premium_lifetime';
const premiumIds = {premiumMonthly, premiumYearly, premiumLifetime};

/// Drawn themes that are free; the rest, and bundled photos, need Premium.
const freeThemes = {'emerald', 'minimal', 'night'};

/// Premium purchase state, using Google Play Billing.
///
/// Note: purchases are checked on the phone only. Before earning real money,
/// consider adding server-side verification so purchases can't be faked.
class Premium extends ChangeNotifier {
  bool _purchased = false;
  bool debugUnlock = false; // testing only, never shown in release builds
  bool storeAvailable = false;
  bool busy = false;
  String? message;
  List<ProductDetails> products = [];
  StreamSubscription<List<PurchaseDetails>>? _sub;
  bool _sawActive = false;

  bool get active => _purchased || debugUnlock;

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    _purchased = p.getBool('premium') ?? false;
    debugUnlock = kDebugMode && (p.getBool('premiumDebug') ?? false);
    notifyListeners();
    if (!isAndroidDevice) return;

    final iap = InAppPurchase.instance;
    _sub ??= iap.purchaseStream.listen(_onPurchases, onError: (_) {});
    try {
      storeAvailable = await iap.isAvailable();
      if (!storeAvailable) return;
      final res = await iap.queryProductDetails(premiumIds);
      const order = [premiumMonthly, premiumYearly, premiumLifetime];
      products = res.productDetails.toList()..sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));
      notifyListeners();

      // Ask Play what the user still owns. Expired subscriptions are not
      // returned, so if nothing comes back, Premium is switched off.
      _sawActive = false;
      await iap.restorePurchases();
      Future.delayed(const Duration(seconds: 20), () {
        if (!_sawActive && storeAvailable && _purchased) _setPurchased(false);
      });
    } catch (_) {
      // Store not reachable: keep the last known state.
    }
  }

  Future<void> _setPurchased(bool v) async {
    _purchased = v;
    final p = await SharedPreferences.getInstance();
    await p.setBool('premium', v);
    notifyListeners();
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final p in list) {
      if (!premiumIds.contains(p.productID)) continue;
      switch (p.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          _sawActive = true;
          message = null;
          await _setPurchased(true);
        case PurchaseStatus.pending:
          message = 'pending';
        case PurchaseStatus.error:
          message = p.error?.message;
        case PurchaseStatus.canceled:
          message = null;
      }
      if (p.pendingCompletePurchase) {
        await InAppPurchase.instance.completePurchase(p);
      }
    }
    busy = false;
    notifyListeners();
  }

  Future<void> buy(ProductDetails d) async {
    busy = true;
    message = null;
    notifyListeners();
    try {
      // On Google Play, subscriptions and the lifetime product are both bought this way.
      await InAppPurchase.instance.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: d));
    } catch (e) {
      busy = false;
      message = '$e';
      notifyListeners();
    }
  }

  Future<void> restore() async {
    if (!storeAvailable) return;
    busy = true;
    notifyListeners();
    try {
      await InAppPurchase.instance.restorePurchases();
    } catch (_) {}
    Future.delayed(const Duration(seconds: 5), () {
      busy = false;
      notifyListeners();
    });
  }

  Future<void> setDebugUnlock(bool v) async {
    if (!kDebugMode) return;
    debugUnlock = v;
    final p = await SharedPreferences.getInstance();
    await p.setBool('premiumDebug', v);
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
