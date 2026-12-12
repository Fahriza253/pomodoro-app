import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pomodoro_app/domain/common/enums.dart';
import 'package:pomodoro_app/domain/common/result.dart';
import 'package:pomodoro_app/application/tag/tag_config_auto_save.dart';
import 'package:pomodoro_app/domain/tag/system_tags.dart';
import 'package:pomodoro_app/domain/tag/tag.dart';
import 'package:pomodoro_app/domain/tag/tag_config_limits.dart';
import 'package:pomodoro_app/domain/tag/tag_config_validator.dart';
import 'package:pomodoro_app/domain/tag/tag_form_data.dart';
import 'package:pomodoro_app/domain/tag/tag_inputs.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';
import 'package:pomodoro_app/presentation/l10n/l10n_extensions.dart';
import 'package:pomodoro_app/presentation/shared/fluid_bottom_sheet.dart';
import 'package:pomodoro_app/presentation/shared/fluid_overscroll.dart';
import 'package:pomodoro_app/presentation/shared/phosphor_icon_data.dart';
import 'package:pomodoro_app/presentation/tag/tag_config_editor_state.dart';
import 'package:pomodoro_app/presentation/tag/tag_config_slider_field.dart';
import 'package:pomodoro_app/presentation/tag/tag_error_messages.dart';
import 'package:pomodoro_app/presentation/tag/tag_providers.dart';
import 'package:pomodoro_app/presentation/timer/timer_providers.dart';
import 'package:pomodoro_app/presentation/timer/widgets/mode_selector.dart';
import 'package:pomodoro_app/presentation/timer/widgets/tag_swipe_actions.dart';

const _kActionSize = 48.0;
const _kActionPad = 8.0;

/// Settled open height (80%). Overshoot rubber-bands height up to [kTagSelectSheetMaxHeightFraction].
const kTagSelectSheetOpenHeightFraction = kTagSelectSheetMinHeightFraction;

@visibleForTesting
double tagSelectPanelLinearProgressFromDrag({
  required double current,
  required double deltaDy,
  required double sheetHeight,
}) {
  return fluidSheetLinearProgressFromDrag(
    current: current,
    deltaDy: deltaDy,
    sheetHeight: sheetHeight,
  );
}

Future<void> showTagSelectSheet(BuildContext context, WidgetRef ref) async {
  await showFluidBottomSheet<void>(
    context,
    minHeightFraction: kTagSelectSheetMinHeightFraction,
    maxHeightFraction: kTagSelectSheetMaxHeightFraction,
    restHeightFraction: kTagSelectSheetOpenHeightFraction,
    builder: (context, close) => _TagSelectSheet(onClose: close),
  );
}

class _TagSelectSheet extends ConsumerStatefulWidget {
  const _TagSelectSheet({required this.onClose});

  final void Function(Object? result) onClose;

  @override
  ConsumerState<_TagSelectSheet> createState() => _TagSelectSheetState();
}

class _TagSelectSheetState extends ConsumerState<_TagSelectSheet> {
  final _editor = TagConfigEditorState();
  late final TagConfigAutoSave _configAutoSave;
  String? _hydratedTagId;
  String? _openTagId;
  TagFormData? _persistedBaseline;
  bool _creatingTag = false;

  @override
  void initState() {
    super.initState();
    _configAutoSave = TagConfigAutoSave(
      tagUseCases: ref.read(tagUseCasesProvider),
      tagMutationGuard: ref.read(tagMutationGuardProvider),
    );
  }

  bool _tagMutationBlocked(WidgetRef ref) {
    final asyncBlocked = ref.read(tagMutationBlockedProvider);
    return asyncBlocked.when(
      data: (blocked) => blocked,
      loading: () => ref.read(tagMutationGuardProvider).isBlockedInMemory,
      error: (_, _) => ref.read(tagMutationGuardProvider).isBlockedInMemory,
    );
  }

  bool _persistContextValid(String tagId) {
    return mounted && _hydratedTagId == tagId && _persistedBaseline != null;
  }

  void _onPersistOutcome(AppResult<Tag> result) {
    if (result.isErr) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tagErrorMessage(result.error!, context.l10n))),
      );
      return;
    }
    final baseline = _persistedBaseline;
    if (baseline != null) {
      _persistedBaseline = _editor.toPersistedBaseline(baseline);
    }
  }

  void _enqueuePersist(String tagId) {
    if (_hydratedTagId != tagId || _persistedBaseline == null) {
      return;
    }
    _configAutoSave.enqueue(
      tagId: tagId,
      isStillDirty: () {
        final baseline = _persistedBaseline;
        return baseline != null && !_editor.matchesPersisted(baseline);
      },
      buildInput: () => _editor.updateInput(tagId),
      shouldAbort: () => !_persistContextValid(tagId),
      onOutcome: _onPersistOutcome,
    );
  }

  Future<void> _flushBeforeTagChange(String? nextTagId) async {
    final currentId = ref.read(timerUiProvider).selectedTagId;
    if (currentId == null || currentId == nextTagId || _hydratedTagId != currentId) {
      return;
    }
    _enqueuePersist(currentId);
    await _configAutoSave.flush();
  }

  Future<void> _selectTag(String tagId) async {
    if (tagId == ref.read(timerUiProvider).selectedTagId) {
      return;
    }
    await _flushBeforeTagChange(tagId);
    if (!mounted) {
      return;
    }
    setState(() {
      _hydratedTagId = null;
      _persistedBaseline = null;
    });
    ref.read(timerUiProvider.notifier).setTag(tagId);
  }

  Future<void> _createTag() async {
    if (_tagMutationBlocked(ref)) {
      return;
    }
    final l10n = context.l10n;
    final name = await _promptNewTagName(l10n);
    if (name == null || !mounted) {
      return;
    }
    await _submitNewTagName(name, l10n);
  }

  Future<void> _submitNewTagName(String name, AppLocalizations l10n) async {
    setState(() => _creatingTag = true);
    final result = await ref.read(tagUseCasesProvider).createTag(
          CreateTagInput(
            name: name,
            pomodoro: TagModeConfigPomodoro.defaults(),
            flexible: TagModeConfigFlexible.defaults(),
          ),
        );
    if (!mounted) {
      return;
    }
    setState(() => _creatingTag = false);
    if (result.isErr) {
      final message = tagErrorMessage(result.error!, l10n);
      if (result.error!.code == 'TAG_NAME_DUPLICATE') {
        final retry = await _promptNewTagName(
          l10n,
          initialName: name,
          initialError: message,
        );
        if (retry != null && mounted) {
          await _submitNewTagName(retry, l10n);
        }
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
      return;
    }
    setState(() {
      _hydratedTagId = null;
      _persistedBaseline = null;
    });
    ref.read(timerUiProvider.notifier).setTag(result.value!.id);
  }

  Future<String?> _promptNewTagName(
    AppLocalizations l10n, {
    String? initialName,
    String? initialError,
  }) async {
    final controller = TextEditingController(text: initialName ?? '');
    final submitState = _NewTagNameSubmitState(initialError: initialError);
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              const validator = TagConfigValidator();
              final validation = validator.validateTagName(controller.text);
              final canSave = validation.isValid;
              final showNameError =
                  controller.text.trim().isNotEmpty && !validation.isValid;
              final syncNameError = showNameError
                  ? validation.issues.first.message
                  : null;

              Future<void> saveIfValid() async {
                if (!canSave || submitState.checking) {
                  return;
                }
                final trimmed = controller.text.trim();
                setDialogState(() {
                  submitState.checking = true;
                  submitState.error = null;
                });
                final taken = await ref
                    .read(tagUseCasesProvider)
                    .isActiveTagNameTaken(trimmed);
                if (!context.mounted) {
                  return;
                }
                if (taken) {
                  setDialogState(() {
                    submitState.checking = false;
                    submitState.error = l10n.errorTagNameDuplicate;
                  });
                  return;
                }
                if (!context.mounted) {
                  return;
                }
                Navigator.of(context).pop(trimmed);
              }

              return AlertDialog(
                title: Text(l10n.newTag),
                content: TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.tagNameLabel,
                    border: const OutlineInputBorder(),
                    errorText: syncNameError ?? submitState.error,
                  ),
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setDialogState(() => submitState.error = null),
                  onSubmitted: (_) => saveIfValid(),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: canSave && !submitState.checking ? saveIfValid : null,
                    child: submitState.checking
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          )
                        : Text(l10n.saveUpper),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      controller.dispose();
    }
  }

  Widget _buildConfigSection(
    AppLocalizations l10n,
    TimerMode mode,
    String tagId,
    bool configEnabled,
  ) {
    final enabled = configEnabled;

    if (mode == TimerMode.pomodoro) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TagConfigSliderField(
            label: l10n.focusDuration,
            value: _editor.focusMin,
            min: TagConfigLimits.focusMinMin,
            max: TagConfigLimits.focusMaxMin,
            step: TagConfigLimits.focusStepMin,
            suffix: l10n.minutesUnit,
            onChanged: enabled
                ? (v) => setState(() => _editor.focusMin = v)
                : null,
            onChangeEnd: enabled ? (_) => _enqueuePersist(tagId) : null,
          ),
          TagConfigSliderField(
            label: l10n.shortBreakDuration,
            value: _editor.shortBreakMin,
            min: TagConfigLimits.shortBreakMinMin,
            max: TagConfigLimits.shortBreakMaxMin,
            step: TagConfigLimits.shortBreakStepMin,
            suffix: l10n.minutesUnit,
            onChanged: enabled
                ? (v) => setState(() => _editor.shortBreakMin = v)
                : null,
            onChangeEnd: enabled ? (_) => _enqueuePersist(tagId) : null,
          ),
          TagConfigSliderField(
            label: l10n.focusBeforeLongBreak,
            value: _editor.totalCycles,
            min: TagConfigLimits.totalCyclesMin,
            max: TagConfigLimits.totalCyclesMax,
            step: TagConfigLimits.totalCyclesStep,
            suffix: l10n.timesUnit,
            onChanged: enabled
                ? (v) => setState(() => _editor.totalCycles = v)
                : null,
            onChangeEnd: enabled ? (_) => _enqueuePersist(tagId) : null,
          ),
          TagConfigSliderField(
            label: l10n.longBreakDuration,
            value: _editor.longBreakMin,
            min: TagConfigLimits.longBreakMinMin,
            max: TagConfigLimits.longBreakMaxMin,
            step: TagConfigLimits.longBreakStepMin,
            suffix: l10n.minutesUnit,
            onChanged: enabled
                ? (v) => setState(() => _editor.longBreakMin = v)
                : null,
            onChangeEnd: enabled ? (_) => _enqueuePersist(tagId) : null,
          ),
        ],
      );
    }

    final isUnlimited = _editor.defaultDurationMin == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.unlimitedDefaultDuration),
          value: isUnlimited,
          onChanged: enabled
              ? (v) {
                  setState(() {
                    _editor.defaultDurationMin = v ? null : 25;
                  });
                  _enqueuePersist(tagId);
                }
              : null,
        ),
        if (!isUnlimited)
          TagConfigSliderField(
            label: l10n.defaultDuration,
            value: _editor.defaultDurationMin!,
            min: TagConfigLimits.focusMinMin,
            max: TagConfigLimits.focusMaxMin,
            step: TagConfigLimits.focusStepMin,
            suffix: l10n.minutesUnit,
            onChanged: enabled
                ? (v) => setState(() => _editor.defaultDurationMin = v)
                : null,
            onChangeEnd: enabled ? (_) => _enqueuePersist(tagId) : null,
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.reminderEnabled),
          value: _editor.reminderEnabled,
          onChanged: enabled
              ? (v) {
                  setState(() => _editor.reminderEnabled = v);
                  _enqueuePersist(tagId);
                }
              : null,
        ),
        TagConfigSliderField(
          label: l10n.reminderInterval,
          value: _editor.reminderIntervalMin,
          min: TagConfigLimits.reminderMinMinutes,
          max: TagConfigLimits.reminderMaxMinutes,
          step: TagConfigLimits.reminderStepMinutes,
          suffix: l10n.minutesUnit,
          onChanged: enabled && _editor.reminderEnabled
              ? (v) => setState(() => _editor.reminderIntervalMin = v)
              : null,
          onChangeEnd: enabled && _editor.reminderEnabled
              ? (_) => _enqueuePersist(tagId)
              : null,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tagsAsync = ref.watch(timerTagListProvider);
    final ui = ref.watch(timerUiProvider);
    final selectedTagId = ui.selectedTagId;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final formAsync = selectedTagId == null
        ? null
        : ref.watch(tagFormProvider(selectedTagId));

    if (formAsync case AsyncData(:final value) when _hydratedTagId != selectedTagId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || selectedTagId == null) {
          return;
        }
        setState(() {
          _editor.applyFormData(value);
          _persistedBaseline = value;
          _hydratedTagId = selectedTagId;
        });
      });
    }

    final configEnabled = !ref.watch(tagMutationBlockedProvider).when(
          data: (blocked) => blocked,
          loading: () => ref.watch(tagMutationGuardProvider).isBlockedInMemory,
          error: (_, _) => ref.watch(tagMutationGuardProvider).isBlockedInMemory,
        );

    return Padding(
      padding: EdgeInsets.only(bottom: 8 + bottomInset),
      child: tagsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.loadTagsFailed)),
        data: (tags) {
          if (tags.isEmpty) {
            return Center(child: Text(l10n.noTagsYet));
          }
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: ModeSelector(
                  selected: ui.selectedMode,
                  onChanged: ref.read(timerUiProvider.notifier).setMode,
                ),
              ),
              if (formAsync != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: _hydratedTagId == selectedTagId &&
                          _persistedBaseline != null
                      ? _buildConfigSection(
                          l10n,
                          ui.selectedMode,
                          selectedTagId!,
                          configEnabled,
                        )
                      : formAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          error: (_, _) => Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(l10n.loadTagFailed),
                          ),
                          data: (_) => const SizedBox.shrink(),
                        ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.tag,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton.filled(
                      onPressed: configEnabled && !_creatingTag
                          ? _createTag
                          : null,
                      tooltip: l10n.newTagTooltip,
                      icon: const Icon(PresentationPhosphorIcons.plus),
                    ),
                  ],
                ),
              ),
              for (final tag in tags)
                RepaintBoundary(
                  child: _TagSelectRow(
                    key: ValueKey(tag.id),
                    tag: tag,
                    selected: tag.id == ui.selectedTagId,
                    isOpen: _openTagId == tag.id,
                    onExclusiveDragStart: () {
                      if (_openTagId != null && _openTagId != tag.id) {
                        setState(() => _openTagId = null);
                      }
                    },
                    onOpenChanged: (open) {
                      setState(() {
                        _openTagId = open ? tag.id : null;
                      });
                    },
                    onSelect: () => _selectTag(tag.id),
                    onDelete: tag.name == SystemTags.generalName
                        ? null
                        : () => _confirmDelete(tag),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(Tag tag) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteTagConfirmTitle(tag.name)),
        content: Text(l10n.deleteTagConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final result = await ref.read(tagUseCasesProvider).deleteTag(tag.id);
    if (!mounted) {
      return;
    }
    if (result.isErr) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tagErrorMessage(result.error!, l10n))),
      );
      return;
    }
    setState(() {
      if (_openTagId == tag.id) {
        _openTagId = null;
      }
      if (_hydratedTagId == tag.id) {
        _hydratedTagId = null;
      }
    });
  }
}

class _TagSelectRow extends StatelessWidget {
  const _TagSelectRow({
    required this.tag,
    required this.selected,
    required this.isOpen,
    required this.onOpenChanged,
    this.onExclusiveDragStart,
    required this.onSelect,
    this.onDelete,
    super.key,
  });

  final Tag tag;
  final bool selected;
  final bool isOpen;
  final ValueChanged<bool> onOpenChanged;
  final VoidCallback? onExclusiveDragStart;
  final VoidCallback onSelect;
  final VoidCallback? onDelete;

  double get _actionsWidth {
    if (onDelete == null) {
      return 0;
    }
    return _kActionPad + _kActionSize + _kActionPad;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;

    final tile = Material(
      color: scheme.surfaceContainerLow,
      child: ListTile(
        leading: Icon(
          PresentationPhosphorIcons.tag,
          color: selected ? scheme.primary : scheme.onSurface,
        ),
        title: Text(tag.name),
        trailing: selected
            ? Icon(
                PresentationPhosphorIcons.checkCircle(filled: true),
                color: scheme.primary,
              )
            : null,
        onTap: isOpen ? () => onOpenChanged(false) : onSelect,
      ),
    );

    if (onDelete == null) {
      return tile;
    }

    return TagSwipeActions(
      actionsWidth: _actionsWidth,
      isOpen: isOpen,
      onOpenChanged: onOpenChanged,
      onExclusiveDragStart: onExclusiveDragStart,
      actions: (context, revealT) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: _kActionPad),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _ActionIconButton(
                revealT: revealT,
                tooltip: l10n.deleteTag,
                icon: PresentationPhosphorIcons.trashSimple,
                foreground: scheme.onError,
                background: scheme.error,
                onPressed: onDelete,
              ),
            ],
          ),
        );
      },
      child: tile,
    );
  }
}

class _ActionIconButton extends StatelessWidget {
  const _ActionIconButton({
    required this.revealT,
    required this.tooltip,
    required this.icon,
    required this.foreground,
    required this.background,
    required this.onPressed,
  });

  final double revealT;
  final String tooltip;
  final IconData icon;
  final Color foreground;
  final Color background;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = revealT.clamp(0.0, 1.0);
    final size = _kActionSize * t;
    final radius = size * 0.25;
    final iconOpacity = tagSwipeActionIconOpacity(t);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
    );

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: SizedBox(
          width: _kActionSize,
          height: _kActionSize,
          child: Center(
            child: Material(
              color: background,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: shape,
                onTap: t >= 0.8 ? onPressed : null,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Opacity(
                    opacity: iconOpacity,
                    child: Icon(icon, color: foreground, size: 22),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewTagNameSubmitState {
  _NewTagNameSubmitState({String? initialError}) : error = initialError;

  String? error;
  bool checking = false;
}