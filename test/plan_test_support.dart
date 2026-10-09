import 'package:mallang_brain/features/screening/domain/screening_plan.dart';

class FakePlanClock implements MonotonicClock {
  int value = 0;
  @override
  int get elapsedMs => value;
}
