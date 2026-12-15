import 'package:flutter/foundation.dart';

enum AnalysisTransport { mock, http }

/// 유지보수용 정보(서버·모델 버전·오류 코드·음량 dB 등)를 화면에 보일지.
/// debug 빌드에서는 켜지고, release(APK·mweb)에서는 꺼진다. release 에서도 보려면
/// `--dart-define=SHOW_DEV_INFO=true`. 테스트에서 release 화면을 확인할 때만 바꾼다.
bool showDevInfo = kDebugMode || const bool.fromEnvironment('SHOW_DEV_INFO');

class AppConfig {
  const AppConfig({
    this.transport = AnalysisTransport.mock,
    this.apiBaseUrl = 'http://10.0.2.2:8000',
  });

  /// [release] builds must name their mode: a release APK built without
  /// `--dart-define` must not silently show demo (Mock) results, and an HTTP
  /// release must name its server instead of the emulator default address.
  factory AppConfig.fromValues(
    String mode,
    String baseUrl, {
    bool release = false,
    bool modeDefined = true,
    bool baseUrlDefined = true,
  }) {
    if (release && !modeDefined) {
      throw const FormatException(
        '배포 빌드에는 ANALYSIS_MODE(http 또는 mock)를 지정해야 합니다.',
      );
    }
    final transport = switch (mode) {
      'mock' => AnalysisTransport.mock,
      'http' => AnalysisTransport.http,
      _ => throw const FormatException('ANALYSIS_MODE는 mock 또는 http여야 합니다.'),
    };
    if (release && transport == AnalysisTransport.http && !baseUrlDefined) {
      throw const FormatException('배포 빌드에는 API_BASE_URL을 지정해야 합니다.');
    }
    final uri = Uri.tryParse(baseUrl);
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !['', '/'].contains(uri.path)) {
      throw const FormatException('API_BASE_URL에 서버의 http(s) 주소를 입력해주세요.');
    }
    return AppConfig(
      transport: transport,
      apiBaseUrl: baseUrl.replaceFirst(RegExp(r'/$'), ''),
    );
  }
  factory AppConfig.fromEnvironment() {
    const apiBaseUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://10.0.2.2:8000',
    );
    return AppConfig.fromValues(
      const String.fromEnvironment('ANALYSIS_MODE', defaultValue: 'mock'),
      kIsWeb && apiBaseUrl == 'same-origin' ? Uri.base.origin : apiBaseUrl,
      release: kReleaseMode,
      modeDefined: const bool.hasEnvironment('ANALYSIS_MODE'),
      baseUrlDefined: const bool.hasEnvironment('API_BASE_URL'),
    );
  }
  final AnalysisTransport transport;
  final String apiBaseUrl;
  bool get usesHttp => transport == AnalysisTransport.http;
}
