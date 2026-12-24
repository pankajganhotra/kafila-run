import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart'
    show PurchaseStateWrapper;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One-time Google Play purchase that removes every ad. Not a subscription.
const premiumSku = 'premium';

enum BuyState { paid, pending, canceled, failed }

class Bought {
  const Bought(this.sku, this.state, {this.finish = false, this.raw});
  final String sku;
  final BuyState state;

  /// Play refunds a purchase that is not acknowledged within three days.
  final bool finish;
  final Object? raw;
}

/// The part of Google Play Billing the game needs; faked in tests.
abstract class Billing {
  Stream<List<Bought>> get updates;
  Future<Map<String, String>> prices(Set<String> skus);

  /// Null when Play could not be asked, which must never look like "owns nothing".
  Future<List<Bought>?> owned();
  Future<bool> buy(String sku);
  Future<void> finish(Bought b);
}

class PlayBilling implements Billing {
  final _iap = InAppPurchase.instance;
  final _products = <String, ProductDetails>{};

  static Bought _of(PurchaseDetails d) => Bought(
        d.productID,
        switch (d.status) {
          PurchaseStatus.purchased || PurchaseStatus.restored => BuyState.paid,
          PurchaseStatus.pending => BuyState.pending,
          PurchaseStatus.canceled => BuyState.canceled,
          PurchaseStatus.error => BuyState.failed,
        },
        finish: d.pendingCompletePurchase,
        raw: d,
      );

  @override
  Stream<List<Bought>> get updates =>
      _iap.purchaseStream.map((l) => [for (final d in l) _of(d)]);

  @override
  Future<Map<String, String>> prices(Set<String> skus) async {
    if (!await _iap.isAvailable()) return {};
    final r = await _iap.queryProductDetails(skus);
    for (final p in r.productDetails) {
      _products[p.id] = p;
    }
    return {for (final p in r.productDetails) p.id: p.price};
  }

  @override
  Future<List<Bought>?> owned() async {
    if (!await _iap.isAvailable()) return null;
    final r = await _iap
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .queryPastPurchases();
    if (r.error != null) return null;
    return [
      for (final d in r.pastPurchases)
        Bought(
          d.productID,
          d.billingClientPurchase.purchaseState == PurchaseStateWrapper.purchased
              ? BuyState.paid
              : BuyState.pending,
          finish: !d.billingClientPurchase.isAcknowledged,
          raw: d,
        ),
    ];
  }

  @override
  Future<bool> buy(String sku) async {
    final p = _products[sku];
    return p != null &&
        await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: p));
  }

  @override
  Future<void> finish(Bought b) => _iap.completePurchase(b.raw! as PurchaseDetails);
}

/// Premium state on top of [Billing]. Premium is saved first, then acknowledged,
/// so a crash in between is repaired by the next [sync]. Ads stay off while
/// Play cannot be reached: the saved flag is only cleared when Play answers
/// and the purchase is gone (refund).
/// shortcut: trusts Play on the device with no server receipt check.
class Premium extends ChangeNotifier {
  Premium([this._billing]) {
    _sub = _billing?.updates.listen(_onUpdates,
        onError: (Object e) => _say('Google Play had a problem. You were not charged.'));
  }

  /// Game-wide instance; main() installs the real billing.
  static Premium instance = Premium();

  static const _key = 'premium';

  final Billing? _billing;
  StreamSubscription<List<Bought>>? _sub;
  SharedPreferences? _prefs;

  bool owned = false;
  bool pending = false;
  bool busy = false;

  /// Price text from Play, e.g. "₹149.00". Null until Play has answered.
  String? price;
  String? message;

  /// False where there is no Play (web, tests): the sheet and ads logic skip it.
  bool get available => _billing != null;

  void _say(String? m) {
    message = m;
    notifyListeners();
  }

  Future<void> start([SharedPreferences? prefs]) async {
    try {
      _prefs = prefs ?? await SharedPreferences.getInstance();
      owned = _prefs!.getBool(_key) ?? false;
      notifyListeners();
    } catch (_) {}
    try {
      final p = await _billing?.prices({premiumSku});
      price = p?[premiumSku];
    } catch (e) {
      debugPrint('Price failed: $e');
    }
    notifyListeners();
    await sync();
  }

  Future<void> _setOwned(bool v) async {
    owned = v;
    await _prefs?.setBool(_key, v);
  }

  /// Asks Play what this account owns: launch, return to the app, Restore.
  Future<bool> sync() async {
    List<Bought>? list;
    try {
      list = await _billing?.owned();
    } catch (e) {
      debugPrint('Owned query failed: $e');
    }
    if (list == null) return false;
    final mine = list.where((b) => b.sku == premiumSku);
    pending = mine.any((b) => b.state == BuyState.pending);
    final paid = mine.where((b) => b.state == BuyState.paid).toList();
    await _setOwned(paid.isNotEmpty);
    await _acknowledge(paid);
    notifyListeners();
    return true;
  }

  Future<void> restore() async {
    if (!await sync()) {
      return _say('Could not reach Google Play. Check your connection and try again.');
    }
    _say(owned ? 'Premium restored. Ads are off.' : 'No premium purchase found on this Google account.');
  }

  Future<void> buy() async {
    if (busy || pending || owned) return;
    if (price == null) return _say('This is not available from Google Play right now.');
    busy = true;
    _say(null);
    try {
      if (!await _billing!.buy(premiumSku)) {
        busy = false;
        _say('Google Play could not start the purchase.');
      }
    } catch (e) {
      debugPrint('Buy failed: $e');
      busy = false;
      await sync(); // the usual cause is a purchase this account already owns
      _say('Google Play could not start the purchase.');
    }
  }

  Future<void> _onUpdates(List<Bought> list) async {
    for (final b in list.where((b) => b.sku == premiumSku || b.sku.isEmpty)) {
      busy = false;
      if (b.sku.isEmpty) {
        if (b.state == BuyState.paid) await sync();
        continue;
      }
      switch (b.state) {
        case BuyState.paid:
          pending = false;
          await _setOwned(true);
          _say('Premium is on. Thank you.');
        case BuyState.pending:
          pending = true;
          _say('Payment is waiting for approval. Premium turns on when Google Play confirms it.');
        case BuyState.canceled:
          pending = false;
          _say(null);
        case BuyState.failed:
          pending = false;
          _say('The purchase did not go through.');
          await sync(); // covers "already owned"
      }
    }
    await _acknowledge([
      for (final b in list)
        if (b.sku == premiumSku && b.state == BuyState.paid) b,
    ]);
    notifyListeners();
  }

  Future<void> _acknowledge(Iterable<Bought> list) async {
    for (final b in list.where((b) => b.finish)) {
      try {
        await _billing!.finish(b);
      } catch (e) {
        debugPrint('Acknowledge failed, next sync retries: $e');
      }
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
