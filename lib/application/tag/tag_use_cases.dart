import 'package:pomodoro_app/application/tag/tag_mutation_guard.dart';
import 'package:pomodoro_app/data/repositories/tag_repository.dart';
import 'package:pomodoro_app/domain/common/app_error.dart';
import 'package:pomodoro_app/domain/common/result.dart';
import 'package:pomodoro_app/domain/tag/debug_short_tag.dart';
import 'package:pomodoro_app/domain/tag/tag.dart';
import 'package:pomodoro_app/domain/tag/tag_config_validator.dart';
import 'package:pomodoro_app/domain/tag/tag_form_data.dart';
import 'package:pomodoro_app/domain/tag/tag_inputs.dart';

/// UC-03 — tag CRUD with validation and guards (BR-TAG-003–005).
class TagUseCases {
  TagUseCases({
    required this._tagRepository,
    required this._tagMutationGuard,
    TagConfigValidator? validator,
  }) : _validator = validator ?? const TagConfigValidator();

  final TagRepository _tagRepository;
  final TagMutationGuard _tagMutationGuard;
  final TagConfigValidator _validator;

  /// Tag management UI — never includes the debug QA Tag.
  Future<List<Tag>> listTagsForManagement() async {
    final tags = await _tagRepository.listActiveOrdered();
    return DebugShortTag.forManagement(tags);
  }

  /// Timer picker — includes debug Tag only when [DebugShortTag.enabled].
  Future<List<Tag>> listTagsForTimerPicker() async {
    final tags = await _tagRepository.listActiveOrdered();
    return DebugShortTag.forTimerPicker(tags);
  }

  Future<List<Tag>> listTags() => listTagsForManagement();

  Future<bool> isActiveTagNameTaken(String name) {
    return _tagRepository.existsActiveName(name.trim());
  }

  Future<TagFormData> getTagForm(String id) async {
    final withConfigs = await _tagRepository.getWithConfigs(id);
    return TagFormData(
      tag: withConfigs.tag,
      pomodoro: withConfigs.pomodoro,
      flexible: withConfigs.flexible,
    );
  }

  Future<AppResult<Tag>> createTag(CreateTagInput input) async {
    final blocked = await _tagMutationGuard.violationIfBlocked();
    if (blocked != null) {
      return err(blocked);
    }

    final normalized = _normalizeCreate(input);
    final validation = _validator.validateCreate(normalized);
    if (!validation.isValid) {
      return err(tagConfigValidationError(validation));
    }
    if (await _tagRepository.existsActiveName(normalized.name)) {
      return err(_duplicateNameError());
    }
    try {
      final tag = await _tagRepository.create(normalized);
      return ok(tag);
    } on AppError catch (e) {
      return err(e);
    }
  }

  Future<AppResult<Tag>> updateTag(UpdateTagInput input) async {
    final blocked = await _tagMutationGuard.violationIfBlocked();
    if (blocked != null) {
      return err(blocked);
    }

    final normalized = _normalizeUpdate(input);
    final validation = _validator.validateUpdate(normalized);
    if (!validation.isValid) {
      return err(tagConfigValidationError(validation));
    }
    if (await _tagRepository.existsActiveName(
      normalized.name,
      excludeTagId: normalized.id,
    )) {
      return err(_duplicateNameError());
    }

    try {
      final tag = await _tagRepository.update(normalized);
      return ok(tag);
    } on AppError catch (e) {
      return err(e);
    }
  }

  Future<AppResult<void>> deleteTag(String id) async {
    final blocked = await _tagMutationGuard.violationIfBlocked();
    if (blocked != null) {
      return err(blocked);
    }

    try {
      await _tagRepository.softDelete(id);
      return ok();
    } on AppError catch (e) {
      return err(e);
    }
  }

  Future<AppResult<void>> reorderTags(List<String> tagIdsInOrder) async {
    final blocked = await _tagMutationGuard.violationIfBlocked();
    if (blocked != null) {
      return err(blocked);
    }

    try {
      await _tagRepository.reorder(tagIdsInOrder);
      return ok();
    } on AppError catch (e) {
      return err(e);
    }
  }

  CreateTagInput _normalizeCreate(CreateTagInput input) {
    return CreateTagInput(
      name: input.name.trim(),
      pomodoro: input.pomodoro,
      flexible: input.flexible,
    );
  }

  UpdateTagInput _normalizeUpdate(UpdateTagInput input) {
    return UpdateTagInput(
      id: input.id,
      name: input.name.trim(),
      pomodoro: input.pomodoro,
      flexible: input.flexible,
    );
  }

  ValidationError _duplicateNameError() {
    return const ValidationError(
      code: 'TAG_NAME_DUPLICATE',
      message: 'Nama tag sudah digunakan.',
    );
  }
}
