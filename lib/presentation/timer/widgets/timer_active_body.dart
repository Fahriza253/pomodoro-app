import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pomodoro_app/app/timer_providers.dart';
import 'package:pomodoro_app/application/timer/timer_flow_state.dart';
import 'package:pomodoro_app/domain/common/enums.dart';
import 'package:pomodoro_app/presentation/l10n/l10n_extensions.dart';
import 'package:pomodoro_app/presentation/shared/phosphor_icon_data.dart';
import 'package:pomodoro_app/presentation/timer/segment_labels.dart';
import 'package:pomodoro_app/presentation/timer/timer_actions.dart';
import 'package:pomodoro_app/presentation/timer/timer_layout.dart';
import 'package:pomodoro_app/presentation/timer/timer_providers.dart';
import 'package:pomodoro_app/presentation/timer/widgets/slide_to_stop.dart';
import 'package:pomodoro_app/presentation/timer/widgets/timer_active_session_chips.dart';
import 'package:pomodoro_app/presentation/timer/widgets/timer_display_ring.dart';

class TimerActiveBody extends ConsumerWidget {
  const TimerActiveBody({
    required this.isPaused,
    super.key,
  });

  final bool isPaused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(timerFlowChromeProvider).valueOrNull;
    final active = switch (flow) {
      TimerActiveRunningFlow() => flow,
      TimerActivePausedFlow() => flow,
      _ => null,
    };
    if (active == null) {
      return const SizedBox.shrink();
    }

    final l10n = context.l10n;
    final segmentType = switch (active) {
      TimerActiveRunningFlow(:final currentSegmentType) => currentSegmentType,
      TimerActivePausedFlow(:final currentSegmentType) => currentSegmentType,
      _ => null,
    };
    final tagName = switch (active) {
      TimerActiveRunningFlow(:final tagName) => tagName,
      TimerActivePausedFlow(:final tagName) => tagName,
      _ => null,
    };
    final mode = switch (active) {
      TimerActiveRunningFlow(:final mode) => mode,
      TimerActivePausedFlow(:final mode) => mode,
      _ => null,
    };
    final canSkipBreak = switch (active) {
      TimerActiveRunningFlow(:final actions) => actions.canSkipBreak,
      _ => false,
    };
    final canCompleteFlexible = switch (active) {
      TimerActiveRunningFlow(:final actions) => actions.canCompleteFlexible,
      TimerActivePausedFlow(:final actions) => actions.canCompleteFlexible,
      _ => false,
    };

    final isRest = isRestSegment(segmentType);
    return TimerStageLayout(
      header: TimerActiveSessionChips(
        tagName: tagName,
        segmentType: segmentType ?? SegmentType.focus,
        segmentLabel: segmentTypeLabel(l10n, segmentType),
        sessionProgress: pomodoroSessionProgressLabel(active),
      ),
      visual: const LiveTimerDisplayRing(),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TimerControlGroup(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: OutlinedButton(
                  onPressed: isPaused
                      ? () => runTimerAction(
                          context,
                          ref,
                          () => ref.read(timerCoordinatorProvider).resume(),
                        )
                      : () => runTimerAction(
                          context,
                          ref,
                          () => ref.read(timerCoordinatorProvider).pause(),
                        ),
                  style: OutlinedButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: EdgeInsets.zero,
                    minimumSize: const Size.square(56),
                    maximumSize: const Size.square(56),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Semantics(
                    button: true,
                    label: isPaused ? l10n.resume : l10n.pause,
                    child: ExcludeSemantics(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: Tween<double>(
                                begin: 0.92,
                                end: 1,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: Icon(
                          isPaused
                              ? PresentationPhosphorIcons.play()
                              : PresentationPhosphorIcons.pause(filled: true),
                          key: ValueKey(isPaused ? 'resume' : 'pause'),
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const LiveSlideToStop(),
            ],
          ),
          if (isRest && !isPaused && canSkipBreak) ...[
            const SizedBox(height: 12),
            TimerButtonSlot(
              child: TextButton(
                onPressed: () => runTimerAction(
                  context,
                  ref,
                  () => ref.read(timerCoordinatorProvider).skipBreak(),
                ),
                child: Text(l10n.skipBreakUpper),
              ),
            ),
          ],
          if (mode == TimerMode.flexible && canCompleteFlexible) ...[
            const SizedBox(height: 12),
            TimerButtonSlot(
              child: FilledButton(
                onPressed: () => runTimerAction(
                  context,
                  ref,
                  () => ref.read(timerCoordinatorProvider).completeFlexible(),
                ),
                child: Text(l10n.finish.toUpperCase()),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Focus-in-cycle progress, e.g. `1/4` while the first focus is running.
String? pomodoroSessionProgressLabel(TimerFlowState active) {
  final mode = switch (active) {
    TimerActiveRunningFlow(:final mode) => mode,
    TimerActivePausedFlow(:final mode) => mode,
    _ => null,
  };
  final totalFocusInCycle = switch (active) {
    TimerActiveRunningFlow(:final totalFocusInCycle) => totalFocusInCycle,
    TimerActivePausedFlow(:final totalFocusInCycle) => totalFocusInCycle,
    _ => 0,
  };
  final currentSegmentType = switch (active) {
    TimerActiveRunningFlow(:final currentSegmentType) => currentSegmentType,
    TimerActivePausedFlow(:final currentSegmentType) => currentSegmentType,
    _ => null,
  };
  final completedFocusCount = switch (active) {
    TimerActiveRunningFlow(:final completedFocusCount) => completedFocusCount,
    TimerActivePausedFlow(:final completedFocusCount) => completedFocusCount,
    _ => 0,
  };
  if (mode != TimerMode.pomodoro || totalFocusInCycle <= 0) {
    return null;
  }
  final current = currentSegmentType == SegmentType.focus
      ? completedFocusCount + 1
      : completedFocusCount.clamp(1, totalFocusInCycle);
  return '$current/$totalFocusInCycle';
}

/// Per-second display only; keeps [TimerActiveBody] chrome off the tick path.
class LiveTimerDisplayRing extends ConsumerWidget {
  const LiveTimerDisplayRing({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(timerFlowStateProvider).valueOrNull;
    final active = switch (flow) {
      TimerActiveRunningFlow() => flow,
      TimerActivePausedFlow() => flow,
      _ => null,
    };
    if (active == null) {
      return const SizedBox(width: 220, height: 220);
    }
    final displaySec = switch (active) {
      TimerActiveRunningFlow(:final displaySec) => displaySec,
      TimerActivePausedFlow(:final displaySec) => displaySec,
      _ => 0,
    };
    final isCountdown = switch (active) {
      TimerActiveRunningFlow(:final isCountdown) => isCountdown,
      TimerActivePausedFlow(:final isCountdown) => isCountdown,
      _ => true,
    };
    final plannedSec = switch (active) {
      TimerActiveRunningFlow(:final currentPlannedSec) => currentPlannedSec,
      TimerActivePausedFlow(:final currentPlannedSec) => currentPlannedSec,
      _ => null,
    };
    final segmentType = switch (active) {
      TimerActiveRunningFlow(:final currentSegmentType) => currentSegmentType,
      TimerActivePausedFlow(:final currentSegmentType) => currentSegmentType,
      _ => SegmentType.focus,
    };
    return TimerDisplayRing(
      displaySec: displaySec,
      isCountdown: isCountdown,
      plannedSec: plannedSec,
      segmentType: segmentType ?? SegmentType.focus,
    );
  }
}

class LiveSlideToStop extends ConsumerWidget {
  const LiveSlideToStop({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(timerFlowStateProvider).valueOrNull;
    final grace = switch (flow) {
      TimerActiveRunningFlow(:final earlyStopGraceRemainingSec) =>
        earlyStopGraceRemainingSec,
      TimerActivePausedFlow(:final earlyStopGraceRemainingSec) =>
        earlyStopGraceRemainingSec,
      _ => 0,
    };
    final l10n = context.l10n;
    return SlideToStop(
      idleLabel: grace > 0
          ? l10n.stopWithGraceSeconds(grace).toUpperCase()
          : l10n.stop.toUpperCase(),
      onStop: () => stopSession(context, ref),
    );
  }
}