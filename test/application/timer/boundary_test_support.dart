import 'package:pomodoro_app/application/timer/segment_boundary_description.dart';
import 'package:pomodoro_app/domain/timer/models/timer_engine_state.dart';
import 'package:pomodoro_app/domain/timer/timer_engine.dart';

/// Engine-owned completion semantics for application-layer boundary tests.
SegmentBoundaryDescription testSegmentBoundary(
  TimerEngineState before,
  TimerEngineState after,
  DateTime nowUtc,
) {
  return boundaryFromEngineTransition(
    TimerEngine.transitionBetween(before, after, nowUtc),
    nowUtc,
  );
}