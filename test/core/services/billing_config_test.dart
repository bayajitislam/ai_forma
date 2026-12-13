import 'package:ai_forma/core/services/billing/billing_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('env key wins', () {
    expect(
      resolveRevenueCatKey(fromEnvironment: 'test_abc', isAndroid: true),
      'test_abc',
    );
    expect(
      resolveRevenueCatKey(fromEnvironment: 'appl_xyz', isAndroid: false),
      'appl_xyz',
    );
  });

  test('android default is google key', () {
    expect(
      resolveRevenueCatKey(fromEnvironment: '', isAndroid: true),
      'goog_HIfQSqhpynsFMmopppxzTfuIBLE',
    );
  });

  test('ios default is empty', () {
    expect(resolveRevenueCatKey(fromEnvironment: '', isAndroid: false), '');
  });

  test('test store key is never a default', () {
    for (final isAndroid in [true, false]) {
      final key = resolveRevenueCatKey(fromEnvironment: '', isAndroid: isAndroid);
      expect(key.startsWith('test_'), isFalse);
    }
  });
}
