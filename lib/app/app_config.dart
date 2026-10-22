enum AnalysisTransport { mock, http }

class AppConfig {
  const AppConfig({
    this.transport = AnalysisTransport.mock,
    this.apiBaseUrl = 'http://10.0.2.2:8000',
  });
  factory AppConfig.fromValues(String mode, String baseUrl) {
    final transport = switch (mode) {
      'mock' => AnalysisTransport.mock,
      'http' => AnalysisTransport.http,
      _ => throw const FormatException('ANALYSIS_MODE는 mock 또는 http여야 합니다.'),
    };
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
  factory AppConfig.fromEnvironment() => AppConfig.fromValues(
    const String.fromEnvironment('ANALYSIS_MODE', defaultValue: 'mock'),
    const String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://10.0.2.2:8000',
    ),
  );
  final AnalysisTransport transport;
  final String apiBaseUrl;
  bool get usesHttp => transport == AnalysisTransport.http;
}
