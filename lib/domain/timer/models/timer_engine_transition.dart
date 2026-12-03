import 'package:pomodoro_app/domain/timer/models/timer_engine_state.dart';
import 'package:pomodoro_app/domain/timer/segment_completion_semantics.dart';

/// One engine command: state before/after plus durable Segment row effects.
class TimerEngineTransition {
  const TimerEngineTransition({
    required this.before,
    required this.after,
    required this.significant,
    this.completionSemantics,
  });

  final TimerEngineState before;
  final TimerEngineState after;

  /// Phase or Segment index changed in a way that affects durable Segment rows.
  final bool significant;

  /// Non-null when [significant] and Segment rows may need updates.
  final SegmentCompletionSemantics? completionSemantics;
}