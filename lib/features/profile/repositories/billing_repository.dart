import 'package:ai_forma/core/constants/api_endpoint.dart';
import 'package:ai_forma/core/failure/failure.dart';
import 'package:ai_forma/core/network/dio_client.dart';
import 'package:ai_forma/features/profile/models/billing_status_model.dart';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';

class BillingRepository {
  final DioClient _dio;
  BillingRepository(this._dio);

  /// GET /api/billing/status/
  Future<Either<Failure, BillingStatusModel>> getStatus() =>
      _call(() => _dio.get(ApiEndpoint.billingStatus));

  /// POST /api/billing/sync/: the backend asks RevenueCat now. A 503 means
  /// RevenueCat could not be reached; callers treat it as "not confirmed yet".
  Future<Either<Failure, BillingStatusModel>> sync() =>
      _call(() => _dio.post(ApiEndpoint.billingSync));

  Future<Either<Failure, BillingStatusModel>> _call(
    Future<Response> Function() request,
  ) async {
    try {
      final response = await request();
      if ((response.statusCode == 200 || response.statusCode == 201) &&
          response.data is Map<String, dynamic>) {
        return Right(
          BillingStatusModel.fromJson(response.data as Map<String, dynamic>),
        );
      }
      return Left(ServerFailure());
    } on DioException catch (e) {
      if (e.response?.data is Map<String, dynamic>) {
        return Left(
          ApiFailure(
            message: ApiFailure.parseMessage(
              e.response!.data as Map<String, dynamic>,
            ),
          ),
        );
      }
      if (e.response?.statusCode != null) return Left(ServerFailure());
      return Left(NetworkFailure());
    } catch (e) {
      return Left(ServerFailure(message: 'Unexpected error: $e'));
    }
  }
}
