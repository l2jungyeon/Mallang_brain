import 'package:flutter/widgets.dart';

import '../features/programs/adaptive_program.dart';
import '../features/screening/domain/models.dart';

/// Only the latest completed explanation and program levels outlive a route.
/// Drawings and audio remain owned and cleaned up by the screening session.
class AppSession extends ChangeNotifier {
  ScreeningResult? _latestResult;
  ScreeningResult? get latestResult => _latestResult;
  final ProgramHistoryRepository history = MemoryProgramHistoryRepository();

  void rememberResult(ScreeningResult result) {
    if (result.status != JobStatus.succeeded &&
        result.status != JobStatus.partial) {
      return;
    }
    if (identical(_latestResult, result)) return;
    _latestResult = result;
    notifyListeners();
  }
}

class AppSessionScope extends InheritedNotifier<AppSession> {
  const AppSessionScope({
    super.key,
    required AppSession session,
    required super.child,
  }) : super(notifier: session);
  static AppSession? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppSessionScope>()?.notifier;
}
