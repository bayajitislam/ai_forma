import 'package:ai_forma/features/profile/models/billing_status_model.dart';
import 'package:ai_forma/features/profile/repositories/billing_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_dio_client.dart';

void main() {
  group('BillingStatusModel', () {
    test('parses full status', () {
      final status = BillingStatusModel.fromJson({
        'state': 'active_monthly',
        'entitled': true,
        'expires_at': '2027-01-13T00:00:00Z',
        'status': 'active',
        'product_id': 'monthly',
        'store': 'app_store',
      });
      expect(status.state, 'active_monthly');
      expect(status.entitled, isTrue);
      expect(status.expiresAt, DateTime.utc(2027, 1, 13));
      expect(status.productId, 'monthly');
      expect(status.store, 'app_store');
      expect(status.hasPlanDetails, isTrue);
    });

    test('parses nulls', () {
      final status = BillingStatusModel.fromJson({
        'state': null,
        'entitled': null,
        'expires_at': null,
        'product_id': null,
      });
      expect(status.state, '');
      expect(status.entitled, isFalse);
      expect(status.expiresAt, isNull);
      expect(status.productId, isNull);
      expect(status.hasPlanDetails, isFalse);
    });

    test('alpha has no plan details', () {
      final status = BillingStatusModel.fromJson({
        'state': 'alpha',
        'entitled': true,
        'expires_at': '2026-12-18T23:59:59+00:00',
        'product_id': 'monthly',
      });
      expect(status.hasPlanDetails, isFalse);
    });
  });

  group('BillingRepository', () {
    test('status gets billing status', () async {
      final dio = FakeDioClient(data: {'state': 'none', 'entitled': false});
      final result = await BillingRepository(dio).getStatus();
      expect(dio.calls, ['GET /api/billing/status/']);
      expect(result.isRight(), isTrue);
    });

    test('sync posts to billing sync', () async {
      final dio = FakeDioClient(data: {'state': 'active_annual', 'entitled': true});
      final result = await BillingRepository(dio).sync();
      expect(dio.calls, ['POST /api/billing/sync/']);
      expect(result.getOrElse(() => throw 'left').entitled, isTrue);
    });

    test('sync 503 is a Left', () async {
      final dio = FakeDioClient(statusCode: 503, data: {'detail': 'x'});
      final result = await BillingRepository(dio).sync();
      expect(result.isLeft(), isTrue);
    });
  });
}
