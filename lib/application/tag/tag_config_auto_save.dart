import 'package:flutter/foundation.dart';
import 'package:pomodoro_app/application/tag/tag_use_cases.dart';
import 'package:pomodoro_app/application/tag/tag_mutation_guard.dart';
import 'package:pomodoro_app/domain/common/result.dart';
import 'package:pomodoro_app/domain/tag/tag.dart';
import 'package:pomodoro_app/domain/tag/tag_inputs.dart';

/// Runs when a chained persist finishes (validation, occupancy, or repository).
typedef TagConfigPersistOutcomeHandler = void Function(AppResult<Tag> result);

/// UC-03 inline Tag config persist: serialized writes through [TagUseCases.updateTag].
class TagConfigAutoSave {
  TagConfigAutoSave({
    required TagUseCases tagUseCases,
    required this._tagMutationGuard,
  }) : _updateTag = tagUseCases.updateTag;

  @visibleForTesting
  TagConfigAutoSave.direct({
    required this._updateTag,
    required this._tagMutationGuard,
  });

  final Future<AppResult<Tag>> Function(UpdateTagInput input) _updateTag;
  final TagMutationGuard _tagMutationGuard;

  Future<void> _chain = Future<void>.value();

  void enqueue({
    required String tagId,
    required bool Function() isStillDirty,
    required UpdateTagInput Function() buildInput,
    required bool Function() shouldAbort,
    TagConfigPersistOutcomeHandler? onOutcome,
  }) {
    if (_tagMutationGuard.isBlockedInMemory) {
      return;
    }
    _chain = _chain.then(
      (_) => _persistOnce(
        tagId: tagId,
        isStillDirty: isStillDirty,
        buildInput: buildInput,
        shouldAbort: shouldAbort,
        onOutcome: onOutcome,
      ),
    );
  }

  Future<void> flush() => _chain;

  Future<void> _persistOnce({
    required String tagId,
    required bool Function() isStillDirty,
    required UpdateTagInput Function() buildInput,
    required bool Function() shouldAbort,
    TagConfigPersistOutcomeHandler? onOutcome,
  }) async {
    if (shouldAbort()) {
      return;
    }
    if (await _tagMutationGuard.isBlocked()) {
      onOutcome?.call(err(TagMutationGuard.blockedError));
      return;
    }
    if (!isStillDirty()) {
      return;
    }
    final input = buildInput();
    if (input.id != tagId) {
      return;
    }
    final result = await _updateTag(input);
    if (shouldAbort()) {
      return;
    }
    onOutcome?.call(result);
  }
}