import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// [BillingGateway] backed by the RevenueCat SDK.
class RevenueCatBillingGateway implements BillingGateway {
  bool _configured = false;
  final Map<String, Package> _packages = {};

  @override
  bool get isConfigured => _configured;

  @override
  Future<void> configure(String apiKey, {String? appUserId}) async {
    if (apiKey.isEmpty) return;
    final config = PurchasesConfiguration(apiKey)..appUserID = appUserId;
    await Purchases.configure(config);
    _configured = true;
  }

  @override
  Future<bool> isAnonymous() => Purchases.isAnonymous;

  @override
  Future<String?> appUserId() => Purchases.appUserID;

  @override
  Future<void> logIn(String appUserId) async {
    await Purchases.logIn(appUserId);
  }

  @override
  Future<void> logOut() async {
    await Purchases.logOut();
  }

  @override
  Future<List<BillingPlan>> loadPlans() async {
    final offering = (await Purchases.getOfferings()).current;
    _packages.clear();
    if (offering == null) return const [];
    return [
      for (final package in offering.availablePackages)
        _toPlan(package),
    ];
  }

  BillingPlan _toPlan(Package package) {
    _packages[package.identifier] = package;
    final product = package.storeProduct;
    final period = switch (package.packageType) {
      PackageType.monthly => BillingPlanPeriod.monthly,
      PackageType.annual => BillingPlanPeriod.annual,
      _ => BillingPlanPeriod.other,
    };
    return BillingPlan(
      id: package.identifier,
      period: period,
      title: product.title,
      priceString: product.priceString,
      pricePerMonthString:
          period == BillingPlanPeriod.annual ? product.pricePerMonthString : null,
    );
  }

  @override
  Future<PurchaseStatus> purchase(BillingPlan plan) async {
    final package = _packages[plan.id];
    if (package == null) return PurchaseStatus.failed;
    try {
      // The store charged the user. Whether that unlocks Premium is the
      // backend's call, so never report a completed purchase as failed (e.g.
      // a product not yet attached to the entitlement in RevenueCat).
      await Purchases.purchase(PurchaseParams.package(package));
      return PurchaseStatus.success;
    } on PlatformException catch (e) {
      return switch (PurchasesErrorHelper.getErrorCode(e)) {
        PurchasesErrorCode.purchaseCancelledError => PurchaseStatus.cancelled,
        PurchasesErrorCode.paymentPendingError => PurchaseStatus.pending,
        _ => PurchaseStatus.failed,
      };
    }
  }

  @override
  Future<RestoreStatus> restore() async {
    try {
      final info = await Purchases.restorePurchases();
      // Anything active goes to the backend to confirm, not only the exact
      // entitlement key.
      final hasActive =
          info.entitlements.active.isNotEmpty ||
          info.activeSubscriptions.isNotEmpty;
      return hasActive ? RestoreStatus.entitled : RestoreStatus.notEntitled;
    } on PlatformException {
      return RestoreStatus.failed;
    }
  }

  @override
  Future<String?> managementUrl() async {
    if (!_configured) return null;
    try {
      return (await Purchases.getCustomerInfo()).managementURL;
    } on PlatformException {
      return null;
    }
  }
}
