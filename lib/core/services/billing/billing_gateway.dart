/// What the app needs from the store SDK, so screens and tests don't depend
/// on RevenueCat directly. See [RevenueCatBillingGateway].
library;

enum BillingPlanPeriod { monthly, annual, other }

class BillingPlan {
  /// The RevenueCat package identifier, e.g. `$rc_annual`.
  final String id;
  final BillingPlanPeriod period;
  final String title;

  /// Localised price from the store; never hard-coded.
  final String priceString;
  final String? pricePerMonthString;

  const BillingPlan({
    required this.id,
    required this.period,
    required this.title,
    required this.priceString,
    this.pricePerMonthString,
  });
}

enum PurchaseStatus { success, cancelled, pending, failed }

enum RestoreStatus { entitled, notEntitled, failed }

abstract class BillingGateway {
  /// False when no key was available or configuration failed.
  bool get isConfigured;

  Future<void> configure(String apiKey, {String? appUserId});

  Future<bool> isAnonymous();

  /// The store SDK's current app user id (an anonymous id before logIn).
  Future<String?> appUserId();

  Future<void> logIn(String appUserId);

  Future<void> logOut();

  /// Every package of the current offering. Throws on SDK errors.
  Future<List<BillingPlan>> loadPlans();

  Future<PurchaseStatus> purchase(BillingPlan plan);

  Future<RestoreStatus> restore();

  Future<String?> managementUrl();
}
