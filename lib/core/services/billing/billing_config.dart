/// RevenueCat keys. Public SDK keys are safe to ship in the app.
///
/// A build picks its key with `--dart-define=REVENUECAT_API_KEY=<key>`.
/// Without it, Android uses the Google Play key and iOS stays unconfigured
/// until the App Store app exists in RevenueCat. The Test Store key is only
/// ever passed explicitly (debug/QA builds), never a default.
library;

const String kEntitlementId = 'AI-Forma Pro';

const String _googlePlayKey = 'goog_HIfQSqhpynsFMmopppxzTfuIBLE';
const String _appStoreKey = '';

const String revenueCatKeyFromEnvironment = String.fromEnvironment(
  'REVENUECAT_API_KEY',
);

String resolveRevenueCatKey({
  required String fromEnvironment,
  required bool isAndroid,
}) {
  final key = fromEnvironment.trim();
  if (key.isNotEmpty) return key;
  return isAndroid ? _googlePlayKey : _appStoreKey;
}
