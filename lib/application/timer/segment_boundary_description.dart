import 'package:pomodoro_app/application/timer/notification_strings.dart';
import 'package:pomodoro_app/application/timer/timer_flow_state.dart';
import 'package:pomodoro_app/domain/common/enums.dart';
import 'package:pomodoro_app/domain/timer/models/segment_plan.dart';
import 'package:pomodoro_app/domain/timer/models/timer_engine_state.dart';
import 'package:pomodoro_app/domain/timer/models/timer_engine_transition.dart';
import 'package:pomodoro_app/domain/timer/segment_completion_semantics.dart';

/// Title + body for a Pomodoro segment transition (in-app + OS notification).
class SegmentEndCopy {
  const SegmentEndCopy({required this.title, required this.body});

  final String title;
  final String body;

  /// [completedCount] / [totalCount] are Pomodoro **cycle** progress (not segment rows).
  factory SegmentEndCopy.build({
    required NotificationStrings strings,
    required SegmentType finished,
    SegmentType? next,
    required int completedCount,
    required int totalCount,
    bool sessionComplete = false,
  }) {
    final finishedLabel = strings.segmentLabel(finished);
    final done = sessionComplete || next == null;
    if (done) {
      return SegmentEndCopy(
        title: strings.sessionCompleteTitle,
        body: strings.segmentEndBodySessionComplete(
          finishedLabel,
          completedCount,
          totalCount,
        ),
      );
    }
    return SegmentEndCopy(
      title: strings.segmentCompleteTitle(finishedLabel),
      body: strings.segmentEndBodyWithNext(
        finishedLabel,
        strings.segmentLabel(next),
        completedCount,
        totalCount,
      ),
    );
  }
}

/// Cycle progress shown on segment-end / session-complete copy.
typedef SegmentEndCycleProgress = ({int n, int total});

/// Derives user-facing cycle `{n}` / `{total}` after a Pomodoro segment ends.
///
/// [cyclesCompletedAfterSegment] must already reflect engine state *after*
/// the finished segment is applied (long rest increments the counter first).
SegmentEndCycleProgress segmentEndCycleProgress({
  required int cyclesCompletedAfterSegment,
  required int cyclesTarget,
  required SegmentType finished,
  required bool sessionComplete,
}) {
  final total = cyclesTarget;
  if (sessionComplete || finished == SegmentType.longRest) {
    return (n: cyclesCompletedAfterSegment, total: total);
  }
  return (n: cyclesCompletedAfterSegment + 1, total: total);
}

/// Alert / in-app title+body from flow [PomodoroSegmentEndSummary].
extension PomodoroSegmentEndSummaryCopy on PomodoroSegmentEndSummary {
  SegmentEndCopy endCopy(
    NotificationStrings strings, {
    bool sessionComplete = false,
  }) {
    return SegmentEndCopy.build(
      strings: strings,
      finished: finishedType,
      next: nextType,
      completedCount: completedCount,
      totalCount: totalCount,
      sessionComplete: sessionComplete,
    );
  }
}

/// Predicted post-finish cycle count while [current] is still running
/// (used when scheduling the segment-end OS notification).
int cyclesCompletedAfterPredictedFinish({
  required int cyclesCompletedNow,
  required SegmentType current,
}) {
  if (current == SegmentType.longRest) {
    return cyclesCompletedNow + 1;
  }
  return cyclesCompletedNow;
}

/// What finished for a segment-end Alert (when [segmentEndAlert] is non-null).
class SegmentEndAlertTarget {
  const SegmentEndAlertTarget({
    required this.finishedType,
    required this.sessionComplete,
  });

  final SegmentType finishedType;
  final bool sessionComplete;
}

/// How durable Segment sync should apply [SegmentCompletionSemantics].
enum PersistenceHandoff {
  none,
  /// [SessionSegmentWriter.appendAndStart] already marked the new Segment active.
  continueAppend,
}

/// One interpretation of engine before/after for Segment persistence and Alerts.
class SegmentBoundaryDescription {
  const SegmentBoundaryDescription({
    required this.before,
    required this.after,
    required this.significant,
    this.segmentEndAlert,
    this.segmentEndSemantics,
    this.completionSemantics,
  });

  final TimerEngineState before;
  final TimerEngineState after;

  /// Phase or Segment index changed in a way that affects durable Segment rows.
  final bool significant;

  /// Non-null when segment-end Alert routing should run for this transition.
  final SegmentEndAlertTarget? segmentEndAlert;

  /// Finished / next / cycle copy for Alerts and in-app segment-end UI.
  final SegmentEndSemantics? segmentEndSemantics;

  /// Durable Segment row effects for this transition (when [significant]).
  final SegmentCompletionSemantics? completionSemantics;
}

/// Boundary prepared for [SessionSegmentWriter.syncOnTransition].
SegmentBoundaryDescription boundaryForPersistence(
  SegmentBoundaryDescription boundary,
  PersistenceHandoff handoff,
) {
  if (handoff != PersistenceHandoff.continueAppend) {
    return boundary;
  }
  final semantics = boundary.completionSemantics;
  if (semantics == null || semantics.startedSegmentIndex == null) {
    return boundary;
  }
  return SegmentBoundaryDescription(
    before: boundary.before,
    after: boundary.after,
    significant: boundary.significant,
    segmentEndAlert: boundary.segmentEndAlert,
    segmentEndSemantics: boundary.segmentEndSemantics,
    completionSemantics: semantics.withoutStartedSegment(),
  );
}

/// User-visible segment-end meaning: finished Segment, next or wait, cycle progress.
class SegmentEndSemantics {
  const SegmentEndSemantics({
    required this.finishedType,
    required this.nextType,
    required this.completedCount,
    required this.totalCount,
    required this.sessionComplete,
  });

  final SegmentType finishedType;
  final SegmentType? nextType;
  final int completedCount;
  final int totalCount;
  final bool sessionComplete;

  PomodoroSegmentEndSummary get pomodoroSummary => (
    finishedType: finishedType,
    nextType: nextType,
    completedCount: completedCount,
    totalCount: totalCount,
  );

  SegmentEndCopy endCopy(NotificationStrings strings) {
    return SegmentEndCopy.build(
      strings: strings,
      finished: finishedType,
      next: nextType,
      completedCount: completedCount,
      totalCount: totalCount,
      sessionComplete: sessionComplete,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SegmentEndSemantics &&
        other.finishedType == finishedType &&
        other.nextType == nextType &&
        other.completedCount == completedCount &&
        other.totalCount == totalCount &&
        other.sessionComplete == sessionComplete;
  }

  @override
  int get hashCode => Object.hash(
    finishedType,
    nextType,
    completedCount,
    totalCount,
    sessionComplete,
  );
}

SegmentEndSemantics? segmentEndSemanticsFromTransition({
  required TimerEngineState before,
  required TimerEngineState after,
  required bool sessionComplete,
  required bool hasSegmentEndAlert,
}) {
  if (hasSegmentEndAlert) {
    return _semanticsAfterFinishedSegment(
      segments: before.segments,
      finishedIndex: before.currentSegmentIndex,
      sessionComplete: sessionComplete,
      cyclesCompletedAfterSegment: after.pomodoroCyclesCompleted,
      cyclesTarget: after.pomodoroCyclesTarget,
    );
  }
  return segmentEndSemanticsAtPrompt(after);
}

SegmentEndSemantics? segmentEndSemanticsAtPrompt(TimerEngineState state) {
  if (state.phase != EnginePhase.segmentComplete &&
      state.phase != EnginePhase.sessionComplete) {
    return null;
  }
  if (state.segments.isEmpty) {
    return null;
  }
  final index = state.currentSegmentIndex;
  if (index < 0 || index >= state.segments.length) {
    return null;
  }

  final sessionComplete = state.phase == EnginePhase.sessionComplete;
  if (state.isPomodoro) {
    return _semanticsAfterFinishedSegment(
      segments: state.segments,
      finishedIndex: index,
      sessionComplete: sessionComplete,
      cyclesCompletedAfterSegment: state.pomodoroCyclesCompleted,
      cyclesTarget: state.pomodoroCyclesTarget,
    );
  }

  if (!sessionComplete) {
    return null;
  }
  return _semanticsAfterFinishedSegment(
    segments: state.segments,
    finishedIndex: index,
    sessionComplete: true,
    cyclesCompletedAfterSegment: 0,
    cyclesTarget: 0,
  );
}

/// Copy inputs while [state] is still running (OS segment-end schedule).
SegmentEndSemantics? segmentEndSemanticsForRunningSchedule(
  TimerEngineState state,
) {
  if (!state.isPomodoro || state.phase != EnginePhase.running) {
    return null;
  }
  final index = state.currentSegmentIndex;
  if (index < 0 || index >= state.segments.length) {
    return null;
  }
  final finished = state.segments[index].type;
  final nextIndex = index + 1;
  final nextType =
      nextIndex < state.segments.length ? state.segments[nextIndex].type : null;
  final sessionComplete = nextType == null;
  final cyclesAfter = cyclesCompletedAfterPredictedFinish(
    cyclesCompletedNow: state.pomodoroCyclesCompleted,
    current: finished,
  );
  return _semanticsAfterFinishedSegment(
    segments: state.segments,
    finishedIndex: index,
    sessionComplete: sessionComplete,
    cyclesCompletedAfterSegment: cyclesAfter,
    cyclesTarget: state.pomodoroCyclesTarget,
  );
}

SegmentEndSemantics? _semanticsAfterFinishedSegment({
  required List<SegmentPlan> segments,
  required int finishedIndex,
  required bool sessionComplete,
  required int cyclesCompletedAfterSegment,
  required int cyclesTarget,
}) {
  if (finishedIndex < 0 || finishedIndex >= segments.length) {
    return null;
  }
  final finished = segments[finishedIndex].type;
  final nextIndex = finishedIndex + 1;
  final nextType = !sessionComplete && nextIndex < segments.length
      ? segments[nextIndex].type
      : null;
  final progress = segmentEndCycleProgress(
    cyclesCompletedAfterSegment: cyclesCompletedAfterSegment,
    cyclesTarget: cyclesTarget,
    finished: finished,
    sessionComplete: sessionComplete,
  );
  return SegmentEndSemantics(
    finishedType: finished,
    nextType: nextType,
    completedCount: progress.n,
    totalCount: progress.total,
    sessionComplete: sessionComplete,
  );
}

/// Builds Segment boundary metadata for lifecycle and Alerts.
///
/// [significant] and [completionSemantics] MUST come from [TimerEngineTransition]
/// when the transition originated from [TimerEngine].
SegmentBoundaryDescription describeSegmentBoundary({
  required TimerEngineState before,
  required TimerEngineState after,
  required DateTime nowUtc,
  required bool significant,
  SegmentCompletionSemantics? completionSemantics,
}) {
  final alert = significant ? _segmentEndAlert(before, after) : null;
  return SegmentBoundaryDescription(
    before: before,
    after: after,
    significant: significant,
    segmentEndAlert: alert,
    segmentEndSemantics: significant
        ? segmentEndSemanticsFromTransition(
            before: before,
            after: after,
            sessionComplete: alert?.sessionComplete ??
                after.phase == EnginePhase.sessionComplete,
            hasSegmentEndAlert: alert != null,
          )
        : null,
    completionSemantics: significant ? completionSemantics : null,
  );
}

/// Wraps a [TimerEngineTransition] for persistence and segment-end Alerts.
SegmentBoundaryDescription boundaryFromEngineTransition(
  TimerEngineTransition transition,
  DateTime nowUtc,
) {
  return describeSegmentBoundary(
    before: transition.before,
    after: transition.after,
    nowUtc: nowUtc,
    significant: transition.significant,
    completionSemantics: transition.completionSemantics,
  );
}

SegmentEndAlertTarget? _segmentEndAlert(
  TimerEngineState before,
  TimerEngineState after,
) {
  final completedPrompt =
      after.phase == EnginePhase.segmentComplete ||
      after.phase == EnginePhase.sessionComplete;
  final autoAdvanced =
      before.phase == EnginePhase.running &&
      after.phase == EnginePhase.running &&
      before.currentSegmentIndex != after.currentSegmentIndex;
  if ((!completedPrompt && !autoAdvanced) ||
      before.phase != EnginePhase.running) {
    return null;
  }
  final segment = before.currentSegment;
  if (segment == null) {
    return null;
  }
  final isFocusLike =
      segment.type == SegmentType.focus ||
      segment.type == SegmentType.flexible;
  if (!isFocusLike && !segment.isRest) {
    return null;
  }
  return SegmentEndAlertTarget(
    finishedType: segment.type,
    sessionComplete: after.phase == EnginePhase.sessionComplete,
  );
}