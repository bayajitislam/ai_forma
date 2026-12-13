import 'dart:async';

import 'package:ai_forma/core/failure/failure.dart';
import 'package:ai_forma/features/profile/models/billing_status_model.dart';
import 'package:ai_forma/features/profile/repositories/billing_repository.dart';
import 'package:dartz/dartz.dart';

import 'fake_dio_client.dart';

const notEntitledStatus = BillingStatusModel(state: 'none', entitled: false);
const entitledStatus = BillingStatusModel(
  state: 'active_annual',
  entitled: true,
  productId: 'annual',
);

/// [BillingRepository] with queued answers. When a queue is empty it
/// answers "not entitled".
class FakeBillingRepository extends BillingRepository {
  FakeBillingRepository() : super(FakeDioClient());

  final List<Either<Failure, BillingStatusModel>> statusResults = [];
  final List<Either<Failure, BillingStatusModel>> syncResults = [];
  int statusCalls = 0;
  int syncCalls = 0;

  /// When true every call hangs (a stalled network).
  bool hang = false;

  @override
  Future<Either<Failure, BillingStatusModel>> getStatus() async {
    statusCalls++;
    if (hang) return Completer<Either<Failure, BillingStatusModel>>().future;
    return statusResults.isEmpty
        ? const Right(notEntitledStatus)
        : statusResults.removeAt(0);
  }

  @override
  Future<Either<Failure, BillingStatusModel>> sync() async {
    syncCalls++;
    if (hang) return Completer<Either<Failure, BillingStatusModel>>().future;
    return syncResults.isEmpty
        ? const Right(notEntitledStatus)
        : syncResults.removeAt(0);
  }
}
