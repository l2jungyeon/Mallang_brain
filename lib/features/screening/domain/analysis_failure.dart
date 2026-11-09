/// Safe recovery state; never retains input, server bodies or exception text.
enum AnalysisFailure {
  connection,
  timeout,
  serverUnavailable,
  sessionExpired,
  invalidInput,
  invalidResponse,
  analysisFailed,
  unsupported,
  unknown;

  bool get canRetry => switch (this) {
    connection || timeout || serverUnavailable || unknown => true,
    _ => false,
  };
}
