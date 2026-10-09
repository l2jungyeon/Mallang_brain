import 'models.dart';

abstract class ScreeningModule {
  Future<String> submit(SessionInput input);
  Future<ScreeningResult> getStatus(String analysisId);
  Future<void> cancel(String analysisId);
}
