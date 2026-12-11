import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pomodoro_app/app/providers.dart';
import 'package:pomodoro_app/app/timer_providers.dart';
import 'package:pomodoro_app/application/tag/tag_use_cases.dart';
import 'package:pomodoro_app/domain/tag/debug_short_tag.dart';
import 'package:pomodoro_app/domain/tag/tag.dart';
import 'package:pomodoro_app/domain/tag/tag_form_data.dart';

final tagUseCasesProvider = Provider<TagUseCases>((ref) {
  return TagUseCases(
    tagRepository: ref.watch(tagRepositoryProvider),
    timerOccupancy: ref.watch(timerOccupancyProvider),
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

