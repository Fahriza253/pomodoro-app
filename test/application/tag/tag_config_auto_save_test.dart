import 'package:pomodoro_app/application/tag/tag_config_auto_save.dart';
import 'package:pomodoro_app/application/tag/tag_mutation_guard.dart';
import 'package:pomodoro_app/application/timer/session_runtime_context.dart';
import 'package:pomodoro_app/application/timer/timer_occupancy.dart';
import 'package:pomodoro_app/data/database/app_database.dart' hide Tag;
import 'package:pomodoro_app/data/repositories/session_repository.dart';
import 'package:pomodoro_app/domain/common/enums.dart';
import 'package:pomodoro_app/domain/common/result.dart';
import 'package:pomodoro_app/domain/tag/config_snapshot.dart';
import 'package:pomodoro_app/domain/tag/tag.dart';
import 'package:pomodoro_app/domain/tag/tag_inputs.dart';
import 'package:pomodoro_app/domain/session/session_inputs.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

import '../../data/test_database.dart';

void main() {
  group('TagConfigAutoSave', () {
    late AppDatabase db;
    late SessionRepository sessions;
    late SessionRuntimeContext context;
    final updates = <UpdateTagInput>[];
    var updateDelay = Duration.zero;

    TagMutationGuard guardFor(TimerOccupancy occupancy) {
      return TagMutationGuard(timerOccupancy: occupancy);
    }

    TagConfigAutoSave autoSaveFor(TagMutationGuard guard) {
      return TagConfigAutoSave.direct(
        tagMutationGuard: guard,
        updateTag: (input) async {
          updates.add(input);
          if (updateDelay > Duration.zero) {
            await Future<void>.delayed(updateDelay);
          }
          return ok(
            Tag(
              id: input.id,
              name: input.name,
              sortOrder: 0,
              createdAtUtcMs: 0,
              updatedAtUtcMs: 1,
            ),
          );
        },
      );
    }

    UpdateTagInput sampleInput(String id, {String name = 'Study'}) =>
        UpdateTagInput(
          id: id,
          name: name,
          pomodoro: TagModeConfigPomodoro.defaults(),
          flexible: TagModeConfigFlexible.defaults(),
        );

    setUp(() async {
      updates.clear();
      updateDelay = Duration.zero;
      db = await openTestDatabase();
      addTearDown(db.close);
      sessions = DriftSessionRepository(db);
      context = SessionRuntimeContext();
    });

    TimerOccupancy occupancy({EnginePhase phase = EnginePhase.idle}) {
      return TimerOccupancy(
        context: context,
        currentPhase: () => phase,
        sessionRepository: sessions,
      );
    }

    test('skips enqueue when timer occupied in memory', () async {
      context.sessionId = 'sess-1';
      final autoSave = autoSaveFor(guardFor(occupancy()));

      autoSave.enqueue(
        tagId: 't1',
        isStillDirty: () => true,
        buildInput: () => sampleInput('t1'),
        shouldAbort: () => false,
      );
      await autoSave.flush();
      expect(updates, isEmpty);
    });

    test('serializes chained persists', () async {
      final autoSave = autoSaveFor(guardFor(occupancy()));
      updateDelay = const Duration(milliseconds: 40);

      autoSave.enqueue(
        tagId: 't1',
        isStillDirty: () => true,
        buildInput: () => sampleInput('t1'),
        shouldAbort: () => false,
      );
      autoSave.enqueue(
        tagId: 't1',
        isStillDirty: () => true,
        buildInput: () => sampleInput('t1', name: 'Study 2'),
        shouldAbort: () => false,
      );

      await autoSave.flush();
      expect(updates, hasLength(2));
      expect(updates[1].name, 'Study 2');
    });

    test('does not call update when no longer dirty at execution time', () async {
      final autoSave = autoSaveFor(guardFor(occupancy()));
      var dirty = true;

      autoSave.enqueue(
        tagId: 't1',
        isStillDirty: () => dirty,
        buildInput: () => sampleInput('t1'),
        shouldAbort: () => false,
        onOutcome: (_) => dirty = false,
      );
      autoSave.enqueue(
        tagId: 't1',
        isStillDirty: () => dirty,
        buildInput: () => sampleInput('t1'),
        shouldAbort: () => false,
      );

      await autoSave.flush();
      expect(updates, hasLength(1));
    });

    test('aborts before update when shouldAbort returns true', () async {
      final autoSave = autoSaveFor(guardFor(occupancy()));
      var abort = false;

      autoSave.enqueue(
        tagId: 't1',
        isStillDirty: () => true,
        buildInput: () => sampleInput('t1'),
        shouldAbort: () => abort,
      );

      abort = true;
      await autoSave.flush();
      expect(updates, isEmpty);
    });

    test('invokes onOutcome with result', () async {
      final autoSave = autoSaveFor(guardFor(occupancy()));
      AppResult<Tag>? captured;

      autoSave.enqueue(
        tagId: 't1',
        isStillDirty: () => true,
        buildInput: () => sampleInput('t1'),
        shouldAbort: () => false,
        onOutcome: (result) => captured = result,
      );

      await autoSave.flush();
      expect(captured?.isOk, isTrue);
    });

    test('onOutcome receives blocked error when durable session active', () async {
      final generalId = await generalTagId(db);
      final uuid = const Uuid();
      final now = DateTime.utc(2026, 6, 28).millisecondsSinceEpoch;
      await sessions.createSession(
        CreateSessionInput(
          id: uuid.v4(),
          tagId: generalId,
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

      final autoSave = autoSaveFor(guardFor(occupancy()));
      AppResult<Tag>? captured;

      autoSave.enqueue(
        tagId: 't1',
        isStillDirty: () => true,
        buildInput: () => sampleInput('t1'),
        shouldAbort: () => false,
        onOutcome: (result) => captured = result,
      );

      await autoSave.flush();
      expect(updates, isEmpty);
      expect(captured?.error?.code, 'TAG_EDIT_BLOCKED_ACTIVE');
    });
  });
}