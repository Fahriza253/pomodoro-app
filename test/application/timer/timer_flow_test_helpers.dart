import 'package:pomodoro_app/application/timer/timer_flow_state.dart';
import 'package:pomodoro_app/domain/common/enums.dart';

/// Maps unified [TimerFlowState] to engine phase for coordinator regression tests.
EnginePhase enginePhaseForTest(TimerFlowState flow) => switch (flow) {
      TimerIdleSetupFlow() => EnginePhase.idle,
      TimerPomodoroPreStartFlow() => EnginePhase.idle,
      TimerRecoveryOfferFlow() => EnginePhase.idle,
      TimerActiveRunningFlow() => EnginePhase.running,
      TimerActivePausedFlow() => EnginePhase.paused,
      TimerSegmentCompleteFlow() => EnginePhase.segmentComplete,
      TimerSessionCompleteFlow() => EnginePhase.sessionComplete,
    };

TimerMode? modeForTest(TimerFlowState flow) => switch (flow) {
      TimerActiveRunningFlow(:final mode) => mode,
      TimerActivePausedFlow(:final mode) => mode,
      TimerSegmentCompleteFlow(:final mode) => mode,
      TimerSessionCompleteFlow(:final mode) => mode,
      _ => null,
    };

SegmentType? segmentTypeForTest(TimerFlowState flow) => switch (flow) {
      TimerActiveRunningFlow(:final currentSegmentType) => currentSegmentType,
      TimerActivePausedFlow(:final currentSegmentType) => currentSegmentType,
      _ => null,
    };

String? tagIdForTest(TimerFlowState flow) => switch (flow) {
      TimerActiveRunningFlow(:final tagId) => tagId,
      TimerActivePausedFlow(:final tagId) => tagId,
      TimerPomodoroPreStartFlow(:final tagId) => tagId,
      _ => null,
    };

bool isCountdownForTest(TimerFlowState flow) => switch (flow) {
      TimerActiveRunningFlow(:final isCountdown) => isCountdown,
      TimerActivePausedFlow(:final isCountdown) => isCountdown,
      TimerSegmentCompleteFlow(:final isCountdown) => isCountdown,
      TimerSessionCompleteFlow(:final isCountdown) => isCountdown,
      _ => true,
    };

int? displaySecForTest(TimerFlowState flow) => switch (flow) {
      TimerActiveRunningFlow(:final displaySec) => displaySec,
      TimerActivePausedFlow(:final displaySec) => displaySec,
      _ => null,
    };

bool hasSegmentEndSummaryForTest(TimerFlowState flow) => switch (flow) {
      TimerSegmentCompleteFlow(:final pomodoroSummary) =>
        pomodoroSummary != null,
      TimerSessionCompleteFlow(:final pomodoroSummary) =>
        pomodoroSummary != null,
      _ => false,
    };

SegmentType? segmentEndFinishedTypeForTest(TimerFlowState flow) =>
    switch (flow) {
      TimerSegmentCompleteFlow(:final pomodoroSummary) =>
        pomodoroSummary?.finishedType,
      TimerSessionCompleteFlow(:final pomodoroSummary) =>
        pomodoroSummary?.finishedType,
      _ => null,
    };

bool showRecoveryPromptForTest(TimerFlowState flow) =>
    flow is TimerRecoveryOfferFlow;