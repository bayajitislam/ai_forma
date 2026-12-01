import 'package:ai_forma/core/network/dio_client.dart';
import 'package:dio/dio.dart';

/// [DioClient] for widget tests that never touches the network.
///
/// Real HTTP inside `testWidgets` runs outside the fake clock, so awaited
/// calls never complete and the test hangs until its timeout. Every request
/// here completes immediately with [statusCode] and [data] (no body by
/// default, so controllers keep the state the test set up). Requests are
/// recorded in [calls] as `'METHOD url'`.
class FakeDioClient extends DioClient {
  FakeDioClient({this.statusCode = 200, this.data});

  final int statusCode;
  final dynamic data;
  final List<String> calls = [];

  Response _respond(String method, String url) {
    calls.add('$method $url');
    return Response(
      requestOptions: RequestOptions(path: url),
      statusCode: statusCode,
      data: data,
    );
  }

  @override
  Future<Response> get(
    String url, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onReceiveProgress,
  }) async => _respond('GET', url);

  @override
  Future<Response> post(
    String url, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async => _respond('POST', url);

  @override
  Future<Response> put(
    String url, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async => _respond('PUT', url);

  @override
  Future<Response> delete(
    String url, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
  }) async => _respond('DELETE', url);

  @override
  Future<Response> patch(
    String url, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async => _respond('PATCH', url);
}
