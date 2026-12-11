import 'boundary_test_support.dart';
import 'package:pomodoro_app/application/timer/notification_strings.dart';
import 'package:pomodoro_app/application/timer/segment_boundary_description.dart';
import 'package:pomodoro_app/domain/common/enums.dart';
import 'package:pomodoro_app/domain/tag/config_snapshot.dart';
import 'package:pomodoro_app/domain/timer/models/segment_plan.dart';
import 'package:pomodoro_app/domain/timer/models/timer_engine_state.dart';
import 'package:pomodoro_app/domain/timer/segment_completion_semantics.dart';
import 'package:pomodoro_app/domain/timer/timer_engine.dart';
import 'package:test/test.dart';

void main() {
  final started = DateTime.utc(2026, 1, 1, 12);
  const focus = SegmentPlan(
    type: SegmentType.focus,
    plannedSec: 30,
    orderIndex: 0,
  );
  const rest = SegmentPlan(
    type: SegmentType.shortRest,
    plannedSec: 10,
    orderIndex: 1,
  );

  TimerEngineState pomodoroRunning({required int index}) {
    return TimerEngineState(
      phase: EnginePhase.running,
      mode: TimerMode.pomodoro,
      config: ConfigSnapshot.pomodoroDefaults(),
      segments: const [focus, rest],
      currentSegmentIndex: index,
      segmentStartedAtUtc: started,
      sessionStartedAtUtc: started,
    );
  }

  SegmentBoundaryDescription boundaryFor(
    TimerEngineState before,
    TimerEngineState after,
  ) {
    final transition = TimerEngine.transitionBetween(before, after, started);
    return boundaryFromEngineTransition(transition, started);
  }

  group('describeSegmentBoundary', () {
    test('Pomodoro tick into segmentComplete is significant with alert', () {
      final before = pomodoroRunning(index: 0);
      final after = before.copyWith(phase: EnginePhase.segmentComplete);

      final boundary = boundaryFor(before, after);

      expect(boundary.significant, isTrue);
      expect(boundary.segmentEndAlert, isNotNull);
      expect(boundary.segmentEndAlert!.finishedType, SegmentType.focus);
      expect(boundary.segmentEndAlert!.sessionComplete, isFalse);
    });

    test('skipBreak from post-focus wait persists without segment-end Alert', () {
      final before = pomodoroRunning(index: 0).copyWith(
        phase: EnginePhase.segmentComplete,
      );
      final after = pomodoroRunning(index: 1);

      final boundary = boundaryFor(before, after);

      expect(boundary.significant, isTrue);
      expect(boundary.segmentEndAlert, isNull);
    });

    test('skipBreak from running rest auto-advances with break-over alert', () {
      final before = pomodoroRunning(index: 1);
      final after = pomodoroRunning(index: 0).copyWith(
        segmentStartedAtUtc: started.add(const Duration(seconds: 40)),
      );

      final boundary = boundaryFor(before, after);

      expect(boundary.significant, isTrue);
      expect(boundary.segmentEndAlert, isNotNull);
      expect(boundary.segmentEndAlert!.finishedType, SegmentType.shortRest);
    });

    test('advanceSegment from segmentComplete persists without alert', () {
      final before = pomodoroRunning(index: 0).copyWith(
        phase: EnginePhase.segmentComplete,
      );
      final after = pomodoroRunning(index: 1);

      final boundary = boundaryFor(before, after);

      expect(boundary.significant, isTrue);
      expect(boundary.segmentEndAlert, isNull);
    });

    test('sessionComplete from running last Segment persists with alert', () {
      final before = pomodoroRunning(index: 1);
      final after = before.copyWith(phase: EnginePhase.sessionComplete);

      final boundary = boundaryFor(before, after);

      expect(boundary.significant, isTrue);
      expect(boundary.segmentEndAlert, isNotNull);
      expect(boundary.segmentEndAlert!.sessionComplete, isTrue);
    });

    test('running tick without phase or index change is not significant', () {
      final before = pomodoroRunning(index: 0);
      final after = before;

      final boundary = boundaryFor(before, after);

      expect(boundary.significant, isFalse);
      expect(boundary.segmentEndAlert, isNull);
    });
  });

  group('boundaryForPersistence', () {
    test('continueAppend drops startedSegmentIndex for writer', () {
      final semantics = SegmentCompletionSemantics(
        pomodoroFocusCount: 1,
        pomodoroCyclesCompleted: 0,
        sessionReachedTerminal: false,
        startedSegmentIndex: 2,
      );
      final boundary = SegmentBoundaryDescription(
        before: pomodoroRunning(index: 0),
        after: pomodoroRunning(index: 2),
        significant: true,
        completionSemantics: semantics,
      );

      final forWriter = boundaryForPersistence(
        boundary,
        PersistenceHandoff.continueAppend,
      );

      expect(forWriter.completionSemantics?.startedSegmentIndex, isNull);
      expect(forWriter.completionSemantics?.pomodoroFocusCount, 1);
    });
  });

  const flexible = SegmentPlan(
    type: SegmentType.flexible,
    plannedSec: 0,
    orderIndex: 0,
  );

  TimerEngineState pomodoroRunningWithTarget({
    required int index,
    List<SegmentPlan>? segments,
  }) {
    return TimerEngineState(
      phase: EnginePhase.running,
      mode: TimerMode.pomodoro,
      config: ConfigSnapshot.pomodoroDefaults(),
      segments: segments ?? const [focus, rest],
      currentSegmentIndex: index,
      pomodoroCyclesTarget: 4,
      segmentStartedAtUtc: started,
      sessionStartedAtUtc: started,
    );
  }

  group('segmentEndSemanticsAtPrompt', () {
    test('focus wait at segmentComplete matches boundary alert semantics', () {
      final before = pomodoroRunningWithTarget(index: 0);
      final after = before.copyWith(phase: EnginePhase.segmentComplete);
      final boundary = testSegmentBoundary(before, after, started);

      final prompt = segmentEndSemanticsAtPrompt(after);

      expect(prompt, isNotNull);
      expect(boundary.segmentEndSemantics, equals(prompt));
      expect(prompt!.finishedType, SegmentType.focus);
      expect(prompt.nextType, SegmentType.shortRest);
      expect(prompt.completedCount, 1);
      expect(prompt.totalCount, 4);
      expect(prompt.sessionComplete, isFalse);
    });

    test('rest wait at segmentComplete matches boundary alert semantics', () {
      const focus2 = SegmentPlan(
        type: SegmentType.focus,
        plannedSec: 30,
        orderIndex: 2,
      );
      final before = pomodoroRunningWithTarget(
        index: 1,
        segments: const [focus, rest, focus2],
      );
      final after = before.copyWith(phase: EnginePhase.segmentComplete);
      final boundary = testSegmentBoundary(before, after, started);

      final prompt = segmentEndSemanticsAtPrompt(after);
      expect(boundary.segmentEndSemantics, prompt);
      expect(prompt!.finishedType, SegmentType.shortRest);
      expect(prompt.nextType, SegmentType.focus);
    });

    test('session end on last segment', () {
      final before = pomodoroRunningWithTarget(index: 0, segments: const [focus]);
      final after = before.copyWith(
        phase: EnginePhase.sessionComplete,
        pomodoroCyclesCompleted: 4,
      );
      final boundary = testSegmentBoundary(before, after, started);

      final prompt = segmentEndSemanticsAtPrompt(after);

      expect(boundary.segmentEndSemantics, prompt);
      expect(prompt!.sessionComplete, isTrue);
      expect(prompt.nextType, isNull);
      expect(prompt.completedCount, 4);
    });
  });

  group('segmentEndSemanticsFromTransition', () {
    test('auto-start focus after running rest', () {
      const focus2 = SegmentPlan(
        type: SegmentType.focus,
        plannedSec: 30,
        orderIndex: 2,
      );
      final before = pomodoroRunningWithTarget(
        index: 1,
        segments: const [focus, rest, focus2],
      );
      final after = before.copyWith(
        currentSegmentIndex: 2,
        segmentStartedAtUtc: started.add(const Duration(seconds: 40)),
      );
      final boundary = testSegmentBoundary(before, after, started);

      final semantics = boundary.segmentEndSemantics;
      expect(semantics!.finishedType, SegmentType.shortRest);
      expect(semantics.nextType, SegmentType.focus);
    });

    test('auto-start break from running rest', () {
      final before = pomodoroRunningWithTarget(index: 1);
      final after = pomodoroRunningWithTarget(index: 0).copyWith(
        segmentStartedAtUtc: started.add(const Duration(seconds: 40)),
      );
      final boundary = testSegmentBoundary(before, after, started);

      final semantics = boundary.segmentEndSemantics;
      expect(semantics, isNotNull);
      expect(semantics!.finishedType, SegmentType.shortRest);
      expect(semantics.nextType, isNull);
    });

    test('advance from segmentComplete has no alert semantics', () {
      final before = pomodoroRunningWithTarget(index: 0).copyWith(
        phase: EnginePhase.segmentComplete,
      );
      final after = pomodoroRunningWithTarget(index: 1);
      final boundary = testSegmentBoundary(before, after, started);

      expect(boundary.segmentEndAlert, isNull);
      expect(boundary.segmentEndSemantics, isNull);
      expect(segmentEndSemanticsAtPrompt(before), isNotNull);
    });

    test('flexible complete to sessionComplete', () {
      final before = TimerEngineState(
        phase: EnginePhase.running,
        mode: TimerMode.flexible,
        config: ConfigSnapshot.flexibleDefaults(),
        segments: const [flexible],
        currentSegmentIndex: 0,
        segmentStartedAtUtc: started,
        sessionStartedAtUtc: started,
      );
      final after = before.copyWith(phase: EnginePhase.sessionComplete);
      final boundary = testSegmentBoundary(before, after, started);

      final semantics = boundary.segmentEndSemantics;
      expect(semantics, isNotNull);
      expect(semantics!.finishedType, SegmentType.flexible);
      expect(semantics.sessionComplete, isTrue);
      expect(semantics.nextType, isNull);
    });
  });

  group('segmentEndSemanticsForRunningSchedule', () {
    test('running focus predicts next rest and mid-cycle count', () {
      final running = pomodoroRunningWithTarget(index: 0);
      final semantics = segmentEndSemanticsForRunningSchedule(running);
      expect(semantics, isNotNull);
      expect(semantics!.finishedType, SegmentType.focus);
      expect(semantics.nextType, SegmentType.shortRest);
      expect(semantics.completedCount, 1);
      expect(semantics.sessionComplete, isFalse);
    });

    test('running long rest on final segment predicts session end', () {
      const longRest = SegmentPlan(
        type: SegmentType.longRest,
        plannedSec: 20,
        orderIndex: 1,
      );
      final running = pomodoroRunningWithTarget(
        index: 1,
        segments: const [focus, longRest],
      ).copyWith(pomodoroCyclesCompleted: 3);
      final semantics = segmentEndSemanticsForRunningSchedule(running);
      expect(semantics!.finishedType, SegmentType.longRest);
      expect(semantics.nextType, isNull);
      expect(semantics.sessionComplete, isTrue);
      expect(semantics.completedCount, 4);
    });
  });

  group('segmentEndCycleProgress', () {
    test('mid-cycle focus uses current cycle (completed + 1)', () {
      final progress = segmentEndCycleProgress(
        cyclesCompletedAfterSegment: 0,
        cyclesTarget: 4,
        finished: SegmentType.focus,
        sessionComplete: false,
      );
      expect(progress.n, 1);
      expect(progress.total, 4);
    });

    test('long rest uses cyclesCompleted after close', () {
      final progress = segmentEndCycleProgress(
        cyclesCompletedAfterSegment: 1,
        cyclesTarget: 4,
        finished: SegmentType.longRest,
        sessionComplete: false,
      );
      expect(progress.n, 1);
      expect(progress.total, 4);
    });

    test('session complete uses cyclesCompleted', () {
      final progress = segmentEndCycleProgress(
        cyclesCompletedAfterSegment: 4,
        cyclesTarget: 4,
        finished: SegmentType.longRest,
        sessionComplete: true,
      );
      expect(progress.n, 4);
      expect(progress.total, 4);
    });

    test('default tag target stays 4 (never segment-row 32)', () {
      final progress = segmentEndCycleProgress(
        cyclesCompletedAfterSegment: 0,
        cyclesTarget: 4,
        finished: SegmentType.shortRest,
        sessionComplete: false,
      );
      expect(progress.total, 4);
      expect(progress.total, isNot(32));
    });
  });

  group('cyclesCompletedAfterPredictedFinish', () {
    test('long rest predicts +1 before engine increments', () {
      expect(
        cyclesCompletedAfterPredictedFinish(
          cyclesCompletedNow: 0,
          current: SegmentType.longRest,
        ),
        1,
      );
    });

    test('focus leaves completed unchanged', () {
      expect(
        cyclesCompletedAfterPredictedFinish(
          cyclesCompletedNow: 2,
          current: SegmentType.focus,
        ),
        2,
      );
    });
  });

  group('SegmentEndCopy', () {
    test('focus → short break includes finished, next, and cycle progress', () {
      final copy = SegmentEndCopy.build(
        strings: NotificationStrings.en,
        finished: SegmentType.focus,
        next: SegmentType.shortRest,
        completedCount: 1,
        totalCount: 4,
      );
      expect(copy.title, 'Focus complete');
      expect(
        copy.body,
        'Focus finished. Next: Short break. Cycle 1 of 4.',
      );
    });

    test('short break → focus', () {
      final copy = SegmentEndCopy.build(
        strings: NotificationStrings.en,
        finished: SegmentType.shortRest,
        next: SegmentType.focus,
        completedCount: 1,
        totalCount: 4,
      );
      expect(copy.title, 'Short break complete');
      expect(
        copy.body,
        'Short break finished. Next: Focus. Cycle 1 of 4.',
      );
    });

    test('last segment uses session-complete cycle copy', () {
      final copy = SegmentEndCopy.build(
        strings: NotificationStrings.id,
        finished: SegmentType.longRest,
        next: null,
        completedCount: 4,
        totalCount: 4,
        sessionComplete: true,
      );
      expect(copy.title, 'Session selesai');
      expect(
        copy.body,
        'Istirahat panjang selesai. Session selesai. Siklus 4 dari 4.',
      );
    });
  });

  group('PomodoroSegmentEndSummary.endCopy', () {
    test('matches SegmentEndCopy.build for segment wait', () {
      const summary = (
        finishedType: SegmentType.focus,
        nextType: SegmentType.shortRest,
        completedCount: 1,
        totalCount: 4,
      );
      final expected = SegmentEndCopy.build(
        strings: NotificationStrings.en,
        finished: summary.finishedType,
        next: summary.nextType,
        completedCount: summary.completedCount,
        totalCount: summary.totalCount,
      );
      final copy = summary.endCopy(NotificationStrings.en);
      expect(copy.title, expected.title);
      expect(copy.body, expected.body);
    });
  });
}