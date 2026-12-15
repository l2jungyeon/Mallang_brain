import 'package:dio/dio.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.code, {this.retryable = false, this.statusCode});
  final String code;
  final bool retryable;
  final int? statusCode;
  @override
  String toString() => 'API 처리 실패 ($code)';
}

/// HTTPS 공개 서버의 앱 접근 토큰(`--dart-define=APP_ACCESS_TOKEN=…`). 서버의
/// APP_ACCESS_TOKEN 과 같아야 한다. 사용자 인증이 아니라 아무나 두드리는 것을 막는 수준
/// (APK에서 꺼낼 수 있음). 비어 있으면 헤더를 보내지 않는다(개발 서버·adb reverse).
const appAccessToken = String.fromEnvironment('APP_ACCESS_TOKEN');

/// No interceptors/logging and no implicit local-Mock fallback.
class ApiClient {
  ApiClient(String baseUrl, {Dio? dio, String accessToken = appAccessToken})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: '$baseUrl/api/v1/',
              connectTimeout: const Duration(seconds: 10),
              sendTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 10),
              followRedirects: false,
              headers: {if (accessToken.isNotEmpty) 'X-App-Token': accessToken},
            ),
          );
  final Dio dio;

  Future<dynamic> get(
    String path, {
    CancelToken? token,
    Duration? receiveTimeout,
  }) => _send('GET', path, token: token, receiveTimeout: receiveTimeout);
  Future<dynamic> delete(String path) => _send('DELETE', path);
  Future<dynamic> post(
    String path, {
    Object? data,
    CancelToken? token,
    Duration? receiveTimeout,
  }) => _send(
    'POST',
    path,
    data: data,
    token: token,
    receiveTimeout: receiveTimeout,
  );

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
    Duration? receiveTimeout,
  }) async {
    try {
      if (token?.isCancelled == true) throw const ApiFailure('CANCELLED');
      final response = await dio.request<dynamic>(
        path,
        data: data,
        options: Options(
          method: method,
          headers: {'Idempotency-Key': ?key},
          receiveTimeout: receiveTimeout,
        ),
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
