import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pomodoro_app/app/providers.dart';
import 'package:pomodoro_app/app/timer_providers.dart';
import 'package:pomodoro_app/application/tag/tag_mutation_guard.dart';
import 'package:pomodoro_app/application/tag/tag_use_cases.dart';
import 'package:pomodoro_app/domain/tag/debug_short_tag.dart';
import 'package:pomodoro_app/domain/tag/tag.dart';
import 'package:pomodoro_app/domain/tag/tag_form_data.dart';

final tagMutationGuardProvider = Provider<TagMutationGuard>((ref) {
  return TagMutationGuard(
    timerOccupancy: ref.watch(timerOccupancyProvider),
  );
});

/// True when BR-TAG-005 blocks Tag mutation (runtime and/or durable active Session).
final tagMutationBlockedProvider = StreamProvider<bool>((ref) async* {
  final guard = ref.watch(tagMutationGuardProvider);
  final sessions = ref.watch(sessionRepositoryProvider);
  final coordinator = ref.watch(timerCoordinatorProvider);

  Future<bool> readBlocked() => guard.isBlocked();

  yield await readBlocked();

  final updates = StreamController<void>.broadcast();
  final sessionSub =
      sessions.watchActiveSession().listen((_) => updates.add(null));
  final flowSub = coordinator.flowState.listen((_) => updates.add(null));
  ref.onDispose(() {
    sessionSub.cancel();
    flowSub.cancel();
    unawaited(updates.close());
  });

  await for (final _ in updates.stream) {
    yield await readBlocked();
  }
});

final tagUseCasesProvider = Provider<TagUseCases>((ref) {
  return TagUseCases(
    tagRepository: ref.watch(tagRepositoryProvider),
    tagMutationGuard: ref.watch(tagMutationGuardProvider),
  );
});

/// Tag management / statistics — never includes Debug 5s.
final tagListProvider = StreamProvider<List<Tag>>((ref) {
  return ref
      .watch(tagRepositoryProvider)
      .watchActiveOrdered()
      .map(DebugShortTag.forManagement);
});

/// Timer picker — includes Debug 5s only when [DebugShortTag.enabled].
final timerTagListProvider = StreamProvider<List<Tag>>((ref) {
  return ref
      .watch(tagRepositoryProvider)
      .watchActiveOrdered()
      .map(DebugShortTag.forTimerPicker);
});

final tagFormProvider =
    FutureProvider.autoDispose.family<TagFormData, String>((ref, tagId) async {
      return ref.watch(tagUseCasesProvider).getTagForm(tagId);
    });

