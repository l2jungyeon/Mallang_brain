import 'dart:async';

import '../../../core/api_client.dart';
import '../domain/analysis_failure.dart';

AnalysisFailure mapAnalysisFailure(Object error) {
  if (error is TimeoutException) return AnalysisFailure.timeout;
  if (error is FormatException) return AnalysisFailure.invalidResponse;
  if (error is! ApiFailure) return AnalysisFailure.unknown;

  final known = switch (error.code) {
    'NETWORK_TIMEOUT' => AnalysisFailure.timeout,
    'SESSION_NOT_FOUND' ||
    'ANALYSIS_NOT_FOUND' ||
    'ATTEMPT_NOT_FOUND' => AnalysisFailure.sessionExpired,
    'DEMO_TRANSIENT_FAILURE' ||
    'DEVELOPMENT_CAPACITY' => AnalysisFailure.serverUnavailable,
    'INVALID_RESPONSE' ||
    'RESPONSE_IDENTITY_MISMATCH' => AnalysisFailure.invalidResponse,
    'UPLOAD_CONSENT_REQUIRED' ||
    'UNSUPPORTED_TASK' ||
    'UNSUPPORTED_SERVER' => AnalysisFailure.unsupported,
    'SESSION_INPUT_CHANGED' ||
    'INCOMPLETE_INPUT' ||
    'MISSING_INPUT' ||
    'INPUT_IDENTITY_MISMATCH' ||
    'INPUT_FILE_CHANGED' ||
    'INPUT_FILE_UNAVAILABLE' ||
    'IDEMPOTENCY_CONFLICT' ||
    'ATTEMPT_ALREADY_EXISTS' ||
    'UNEXPECTED_TASK' ||
    'INVALID_MULTIPART_FIELDS' ||
    'UNSUPPORTED_MEDIA' ||
    'FILE_TOO_LARGE' ||
    'INPUT_ASSET_MISMATCH' ||
    'TASK_PLAN_MISMATCH' ||
    'ASSET_OWNERSHIP_MISMATCH' ||
    'VALIDATION_ERROR' => AnalysisFailure.invalidInput,
    _ => null,
  };
  if (known != null && !known.canRetry) return known;

  // HTTP status is needed when a proxy/server returns no structured error body.
  final status = error.statusCode;
  if (status == 404) return AnalysisFailure.sessionExpired;
  if (status == 408 || status == 504) return AnalysisFailure.timeout;
  if (status == 429 || (status != null && status >= 500)) {
    return AnalysisFailure.serverUnavailable;
  }
  if (status == 401 || status == 403) return AnalysisFailure.unsupported;
  if ([400, 409, 413, 415, 422].contains(status)) {
    return AnalysisFailure.invalidInput;
  }
  if (status != null) return AnalysisFailure.invalidResponse;
  if (known != null) return known;
  if (error.code == 'NETWORK_ERROR' || error.retryable) {
    return AnalysisFailure.connection;
  }
  return AnalysisFailure.unknown;
}
