import 'dart:async';

import 'package:ai_forma/core/services/billing/billing_gateway.dart';

/// [BillingGateway] for tests: records every call in [calls] and returns
/// whatever the test set up. Set [purchaseCompleter] to hold a purchase open.
class FakeBillingGateway implements BillingGateway {
  FakeBillingGateway({this.configured = true});

  bool configured;
  bool anonymous = false;
  List<BillingPlan> plans = const [];
  Object? loadPlansError;
  PurchaseStatus purchaseResult = PurchaseStatus.success;
  Completer<PurchaseStatus>? purchaseCompleter;
  RestoreStatus restoreResult = RestoreStatus.notEntitled;
  String? managementUrlResult;
  Object? logInError;

  /// The SDK's current app user id; [logIn] sets it when it succeeds.
  String? appUserIdValue;
  final List<String> calls = [];

  @override
  bool get isConfigured => configured;

  @override
  Future<void> configure(String apiKey, {String? appUserId}) async {
    calls.add('configure $apiKey ${appUserId ?? '-'}');
    configured = true;
  }

  @override
  Future<bool> isAnonymous() async => anonymous;

  @override
  Future<void> logIn(String appUserId) async {
    calls.add('logIn $appUserId');
    if (logInError != null) throw logInError!;
    appUserIdValue = appUserId;
  }

  @override
  Future<String?> appUserId() async => appUserIdValue;

  @override
  Future<void> logOut() async => calls.add('logOut');

  @override
  Future<List<BillingPlan>> loadPlans() async {
    calls.add('loadPlans');
    if (loadPlansError != null) throw loadPlansError!;
    return plans;
  }

  @override
  Future<PurchaseStatus> purchase(BillingPlan plan) async {
    calls.add('purchase ${plan.id}');
    if (purchaseCompleter != null) return purchaseCompleter!.future;
    return purchaseResult;
  }

  @override
  Future<RestoreStatus> restore() async {
    calls.add('restore');
    return restoreResult;
  }

  @override
  Future<String?> managementUrl() async => managementUrlResult;
}

const monthlyPlan = BillingPlan(
  id: r'$rc_monthly',
  period: BillingPlanPeriod.monthly,
  title: 'Monthly',
  priceString: r'A$29.99',
);

const annualPlan = BillingPlan(
  id: r'$rc_annual',
  period: BillingPlanPeriod.annual,
  title: 'Annual',
  priceString: r'A$299.99',
  pricePerMonthString: r'A$25.00',
);

const lifetimePlan = BillingPlan(
  id: r'$rc_lifetime',
  period: BillingPlanPeriod.other,
  title: 'Lifetime',
  priceString: r'A$999.99',
);
