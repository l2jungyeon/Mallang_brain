import 'package:dio/dio.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.code, {this.retryable = false, this.statusCode});
  final String code;
  final bool retryable;
  final int? statusCode;
  @override
  String toString() => 'API 처리 실패 ($code)';
}

/// No interceptors/logging and no implicit local-Mock fallback.
class ApiClient {
  ApiClient(String baseUrl, {Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: '$baseUrl/api/v1/',
              connectTimeout: const Duration(seconds: 10),
              sendTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 10),
              followRedirects: false,
            ),
          );
  final Dio dio;

  Future<dynamic> get(String path, {CancelToken? token}) =>
      _send('GET', path, token: token);
  Future<dynamic> delete(String path) => _send('DELETE', path);
  Future<dynamic> post(String path, {Object? data, CancelToken? token}) =>
      _send('POST', path, data: data, token: token);

  /// Retries only transport failures with the SAME key and fresh multipart body.
  Future<dynamic> create(
    String path,
    String key,
    Object Function() body,
    CancelToken token,
  ) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await _send('POST', path, data: body(), key: key, token: token);
      } on ApiFailure catch (error) {
        if (attempt >= 1 || !error.retryable || token.isCancelled) rethrow;
      }
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? data,
    String? key,
    CancelToken? token,
  }) async {
    try {
      if (token?.isCancelled == true) throw const ApiFailure('CANCELLED');
      final response = await dio.request<dynamic>(
        path,
        data: data,
        options: Options(method: method, headers: {'Idempotency-Key': ?key}),
        cancelToken: token,
      );
      return response.data;
    } on DioException catch (error) {
      final timedOut = [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ].contains(error.type);
      final transient =
          timedOut || error.type == DioExceptionType.connectionError;
      var code = error.type == DioExceptionType.cancel
          ? 'CANCELLED'
          : timedOut
          ? 'NETWORK_TIMEOUT'
          : error.response != null
          ? 'HTTP_ERROR'
          : 'NETWORK_ERROR';
      final body = error.response?.data;
      if (body is Map && body['error'] is Map) {
        final candidate = (body['error'] as Map)['code'];
        if (candidate is String &&
            RegExp(r'^[A-Z_]{1,80}$').hasMatch(candidate)) {
          code = candidate;
        }
      }
      throw ApiFailure(
        code,
        retryable: transient,
        statusCode: error.response?.statusCode,
      );
    }
  }
}
