import 'package:flutter_test/flutter_test.dart';
import 'package:mallang_brain/core/api_client.dart';
import 'package:mallang_brain/features/screening/data/analysis_failure_mapper.dart';
import 'package:mallang_brain/features/screening/domain/analysis_failure.dart';

void main() {
  test('app access token is sent only when the build defines one', () {
    final open = ApiClient('https://example.test');
    addTearDown(() => open.dio.close(force: true));
    // 테스트 빌드는 APP_ACCESS_TOKEN 을 정의하지 않는다 → 헤더 없음.
    expect(appAccessToken, isEmpty);
    expect(open.dio.options.headers.containsKey('X-App-Token'), isFalse);

    final protected = ApiClient(
      'https://example.test',
      accessToken: 'synthetic-token',
    );
    addTearDown(() => protected.dio.close(force: true));
    expect(protected.dio.options.headers['X-App-Token'], 'synthetic-token');
    expect(protected.dio.options.baseUrl, 'https://example.test/api/v1/');
  });

  test(
    'server token rejection is shown as an unsupported server, not retried',
    () {
      final failure = mapAnalysisFailure(
        const ApiFailure('UNAUTHORIZED', statusCode: 401),
      );
      expect(failure, AnalysisFailure.unsupported);
      expect(failure.canRetry, isFalse);
    },
  );
}
