import 'package:pomodoro_app/application/timer/session_runtime_context.dart';
import 'package:pomodoro_app/application/timer/timer_occupancy.dart';
import 'package:pomodoro_app/data/repositories/session_repository.dart';
import 'package:pomodoro_app/domain/common/app_error.dart';
import 'package:pomodoro_app/domain/common/enums.dart';
import 'package:pomodoro_app/domain/tag/config_snapshot.dart';
import 'package:pomodoro_app/domain/session/session_inputs.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../../data/test_database.dart';

void main() {
  group('TimerOccupancy', () {
    late SessionRepository sessions;
    late SessionRuntimeContext context;
    late String seededGeneralTagId;

    setUp(() async {
      final db = await openTestDatabase();
      addTearDown(db.close);
      seededGeneralTagId = await generalTagId(db);
      sessions = DriftSessionRepository(db);
      context = SessionRuntimeContext();
    });

    TimerOccupancy occupancy({
      EnginePhase phase = EnginePhase.idle,
    }) {
      return TimerOccupancy(
        context: context,
        currentPhase: () => phase,
        sessionRepository: sessions,
      );
    }

    test('isOccupiedInMemory when sessionId bound', () {
      context.sessionId = 'sess-1';
      expect(occupancy().isOccupiedInMemory, isTrue);
    });

    test('isOccupiedInMemory when engine not idle', () {
      expect(
        occupancy(phase: EnginePhase.running).isOccupiedInMemory,
        isTrue,
      );
    });

    test('isTimerOccupied when durable active row exists', () async {
      final uuid = const Uuid();
      final sessionId = uuid.v4();
      final now = DateTime.utc(2026, 6, 28).millisecondsSinceEpoch;
      await sessions.createSession(
        CreateSessionInput(
          id: sessionId,
          tagId: seededGeneralTagId,
          mode: TimerMode.flexible,
          configSnapshot: ConfigSnapshot.flexibleDefaults(),
          startedAtUtcMs: now,
          timelineDate: '2026-06-28',
          segments: [
            CreateSegmentInput(
              id: uuid.v4(),
              type: SegmentType.flexible,
              orderIndex: 0,
              plannedSec: 0,
              segmentStatus: SegmentStatus.active,
              startedAtUtcMs: now,
            ),
          ],
        ),
      );

      expect(await occupancy().isTimerOccupied(), isTrue);
    });

    test('guardVacant throws when durable active row exists', () async {
      final uuid = const Uuid();
      final sessionId = uuid.v4();
      final now = DateTime.utc(2026, 6, 28).millisecondsSinceEpoch;
      await sessions.createSession(
        CreateSessionInput(
          id: sessionId,
          tagId: seededGeneralTagId,
          mode: TimerMode.flexible,
          configSnapshot: ConfigSnapshot.flexibleDefaults(),
          startedAtUtcMs: now,
          timelineDate: '2026-06-28',
          segments: [
            CreateSegmentInput(
              id: uuid.v4(),
              type: SegmentType.flexible,
              orderIndex: 0,
              plannedSec: 0,
              segmentStatus: SegmentStatus.active,
              startedAtUtcMs: now,
            ),
          ],
        ),
      );

      expect(
        () => occupancy().guardVacant(),
        throwsA(
          isA<ConflictError>().having((e) => e.code, 'code', 'TIMER_ACTIVE_SESSION'),
        ),
      );
    });

    test('guardEngaged throws when idle without session id', () async {
      expect(
        () => occupancy().guardEngaged(),
        throwsA(
          isA<ConflictError>().having((e) => e.code, 'code', 'TIMER_NO_ACTIVE_SESSION'),
        ),
      );
    });
  });
}