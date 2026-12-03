/// Durable row update for a Segment that reached [SegmentStatus.completed].
class CompletedSegmentSemantics {
  const CompletedSegmentSemantics({
    required this.segmentIndex,
    required this.actualSec,
    required this.segmentPausedSec,
  });

  final int segmentIndex;
  final int actualSec;
  final int segmentPausedSec;
}

/// Pending or running rest marked [SegmentStatus.skipped] (BR-TIMER-004).
class SkippedRestSemantics {
  const SkippedRestSemantics({required this.segmentIndex});

  final int segmentIndex;
}

/// Engine-authoritative Segment row effects for one lifecycle transition.
class SegmentCompletionSemantics {
  const SegmentCompletionSemantics({
    this.completedSegments = const [],
    this.skippedRests = const [],
    this.startedSegmentIndex,
    this.counterSyncSegmentIndex,
    required this.pomodoroFocusCount,
    required this.pomodoroCyclesCompleted,
    required this.sessionReachedTerminal,
  });

  static const empty = SegmentCompletionSemantics(
    pomodoroFocusCount: 0,
    pomodoroCyclesCompleted: 0,
    sessionReachedTerminal: false,
  );

  final List<CompletedSegmentSemantics> completedSegments;
  final List<SkippedRestSemantics> skippedRests;
  final int? startedSegmentIndex;
  final int? counterSyncSegmentIndex;
  final int pomodoroFocusCount;
  final int pomodoroCyclesCompleted;

  /// Session entered [EnginePhase.sessionComplete] on this transition.
  final bool sessionReachedTerminal;

  bool get hasRowWrites =>
      completedSegments.isNotEmpty ||
      skippedRests.isNotEmpty ||
      startedSegmentIndex != null ||
      counterSyncSegmentIndex != null;

  /// Same row effects without marking a Segment started ([SessionSegmentWriter.appendAndStart] owns that).
  SegmentCompletionSemantics withoutStartedSegment() {
    if (startedSegmentIndex == null) {
      return this;
    }
    return SegmentCompletionSemantics(
      completedSegments: completedSegments,
      skippedRests: skippedRests,
      startedSegmentIndex: null,
      counterSyncSegmentIndex: counterSyncSegmentIndex,
      pomodoroFocusCount: pomodoroFocusCount,
      pomodoroCyclesCompleted: pomodoroCyclesCompleted,
      sessionReachedTerminal: sessionReachedTerminal,
    );
  }
}