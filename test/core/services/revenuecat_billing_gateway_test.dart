import 'package:ai_forma/core/services/billing/billing_gateway.dart';
import 'package:ai_forma/core/services/billing/revenuecat_billing_gateway.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('purchases_flutter');

Map<String, dynamic> _product(String id, double price) => {
  'identifier': id,
  'description': id,
  'title': id,
  'price': price,
  'priceString': '\$$price',
  'currencyCode': 'USD',
};

Map<String, dynamic> _package(String id, String type, String productId) => {
  'identifier': id,
  'packageType': type,
  'product': _product(productId, 9.99),
  'presentedOfferingContext': {'offeringIdentifier': 'default'},
};

Map<String, dynamic> _offerings() {
  final offering = {
    'identifier': 'default',
    'serverDescription': 'default',
    'metadata': <String, Object>{},
    'availablePackages': [_package(r'$rc_monthly', 'MONTHLY', 'monthly')],
  };
  return {
    'all': {'default': offering},
    'current': offering,
  };
}

/// Customer info whose active entitlements are [activeEntitlements] (none by
/// default) and whose active subscriptions are [activeSubscriptions].
Map<String, dynamic> _customerInfo({
  List<String> activeEntitlements = const [],
  List<String> activeSubscriptions = const [],
}) {
  Map<String, dynamic> entitlement(String id) => {
    'identifier': id,
    'isActive': true,
    'willRenew': true,
    'latestPurchaseDate': '2026-12-19T00:00:00Z',
    'originalPurchaseDate': '2026-12-19T00:00:00Z',
    'productIdentifier': 'monthly',
    'isSandbox': true,
    'periodType': 'NORMAL',
    'store': 'TEST_STORE',
    'ownershipType': 'PURCHASED',
  };
  final active = {for (final id in activeEntitlements) id: entitlement(id)};
  return {
    'entitlements': {'all': active, 'active': active},
    'allPurchaseDates': <String, String?>{},
    'activeSubscriptions': activeSubscriptions,
    'allPurchasedProductIdentifiers': activeSubscriptions,
    'nonSubscriptionTransactions': <Object>[],
    'firstSeen': '2026-12-19T00:00:00Z',
    'originalAppUserId': '7',
    'allExpirationDates': <String, String?>{},
    'requestDate': '2026-12-19T00:00:00Z',
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> purchaseCustomerInfo;
  late Map<String, dynamic> restoreCustomerInfo;

  setUp(() {
    purchaseCustomerInfo = _customerInfo();
    restoreCustomerInfo = _customerInfo();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          switch (call.method) {
            case 'getOfferings':
              return _offerings();
            case 'purchasePackage':
              return {
                'customerInfo': purchaseCustomerInfo,
                'transaction': {
                  'transactionIdentifier': 't1',
                  'productIdentifier': 'monthly',
                  'purchaseDate': '2026-12-19T00:00:00Z',
                },
              };
            case 'restorePurchases':
              return restoreCustomerInfo;
            case 'getAppUserID':
              return '7';
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test('completed purchase is success even without the entitlement key', () async {
    // E.g. the store product is not attached to "AI-Forma Pro" yet: the user
    // was still charged, so the backend must be asked, not "failed" shown.
    final gateway = RevenueCatBillingGateway();
    final plans = await gateway.loadPlans();
    expect(await gateway.purchase(plans.single), PurchaseStatus.success);
  });

  test('restore with an active subscription but no entitlement key asks the backend', () async {
    restoreCustomerInfo = _customerInfo(activeSubscriptions: ['monthly']);
    expect(await RevenueCatBillingGateway().restore(), RestoreStatus.entitled);
  });

  test('restore with nothing active is not entitled', () async {
    expect(await RevenueCatBillingGateway().restore(), RestoreStatus.notEntitled);
  });

  test('appUserId reads the SDK user', () async {
    expect(await RevenueCatBillingGateway().appUserId(), '7');
  });
}
