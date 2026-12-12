import 'package:pomodoro_app/domain/common/enums.dart';
import 'package:pomodoro_app/domain/tag/tag.dart';
import 'package:pomodoro_app/domain/tag/tag_config_limits.dart';
import 'package:pomodoro_app/domain/tag/tag_form_data.dart';
import 'package:pomodoro_app/domain/tag/tag_inputs.dart';
import 'package:pomodoro_app/domain/tag/tag_mode_config.dart';

/// In-memory Pomodoro / Flexible fields for one Tag (minutes on the UI boundary).
class TagConfigEditorState {
  TagConfigEditorState();

  String tagName = '';

  bool autoStartBreak = false;
  bool autoStartFocus = false;

  int focusMin = 25;
  int shortBreakMin = 5;
  int longBreakMin = 15;
  int totalCycles = 4;

  int? defaultDurationMin;
  bool reminderEnabled = true;
  int reminderIntervalMin = 25;

  void applyFormData(TagFormData data) {
    tagName = data.tag.name;
    autoStartBreak = data.pomodoro.autoStartBreak ?? false;
    autoStartFocus = data.pomodoro.autoStartFocus ?? false;
    focusMin = TagConfigLimits.snapToGrid(
      TagConfigLimits.secToMinRounded(data.pomodoro.focusDurationSec ?? 1500),
      min: TagConfigLimits.focusMinMin,
      max: TagConfigLimits.focusMaxMin,
      step: TagConfigLimits.focusStepMin,
    );
    shortBreakMin = TagConfigLimits.snapToGrid(
      TagConfigLimits.secToMinRounded(
        data.pomodoro.shortBreakDurationSec ?? 300,
      ),
      min: TagConfigLimits.shortBreakMinMin,
      max: TagConfigLimits.shortBreakMaxMin,
      step: TagConfigLimits.shortBreakStepMin,
    );
    longBreakMin = TagConfigLimits.snapToGrid(
      TagConfigLimits.secToMinRounded(
        data.pomodoro.longBreakDurationSec ?? 900,
      ),
      min: TagConfigLimits.longBreakMinMin,
      max: TagConfigLimits.longBreakMaxMin,
      step: TagConfigLimits.longBreakStepMin,
    );
    totalCycles = TagConfigLimits.snapToGrid(
      data.pomodoro.totalCycles ?? 4,
      min: TagConfigLimits.totalCyclesMin,
      max: TagConfigLimits.totalCyclesMax,
      step: TagConfigLimits.totalCyclesStep,
    );
    defaultDurationMin = data.flexible.defaultDurationSec == null
        ? null
        : TagConfigLimits.snapToGrid(
            TagConfigLimits.secToMinRounded(data.flexible.defaultDurationSec!),
            min: TagConfigLimits.focusMinMin,
            max: TagConfigLimits.focusMaxMin,
            step: TagConfigLimits.focusStepMin,
          );
    reminderEnabled = data.flexible.reminderEnabled ?? true;
    reminderIntervalMin = TagConfigLimits.snapToGrid(
      data.flexible.reminderIntervalMin ?? 25,
      min: TagConfigLimits.reminderMinMinutes,
      max: TagConfigLimits.reminderMaxMinutes,
      step: TagConfigLimits.reminderStepMinutes,
    );
  }

  bool matchesPersisted(TagFormData data) {
  return tagName == data.tag.name &&
      autoStartBreak == (data.pomodoro.autoStartBreak ?? false) &&
      autoStartFocus == (data.pomodoro.autoStartFocus ?? false) &&
      focusMin ==
          TagConfigLimits.snapToGrid(
            TagConfigLimits.secToMinRounded(
              data.pomodoro.focusDurationSec ?? 1500,
            ),
            min: TagConfigLimits.focusMinMin,
            max: TagConfigLimits.focusMaxMin,
            step: TagConfigLimits.focusStepMin,
          ) &&
      shortBreakMin ==
          TagConfigLimits.snapToGrid(
            TagConfigLimits.secToMinRounded(
              data.pomodoro.shortBreakDurationSec ?? 300,
            ),
            min: TagConfigLimits.shortBreakMinMin,
            max: TagConfigLimits.shortBreakMaxMin,
            step: TagConfigLimits.shortBreakStepMin,
          ) &&
      longBreakMin ==
          TagConfigLimits.snapToGrid(
            TagConfigLimits.secToMinRounded(
              data.pomodoro.longBreakDurationSec ?? 900,
            ),
            min: TagConfigLimits.longBreakMinMin,
            max: TagConfigLimits.longBreakMaxMin,
            step: TagConfigLimits.longBreakStepMin,
          ) &&
      totalCycles ==
          TagConfigLimits.snapToGrid(
            data.pomodoro.totalCycles ?? 4,
            min: TagConfigLimits.totalCyclesMin,
            max: TagConfigLimits.totalCyclesMax,
            step: TagConfigLimits.totalCyclesStep,
          ) &&
      defaultDurationMin ==
          (data.flexible.defaultDurationSec == null
              ? null
              : TagConfigLimits.snapToGrid(
                  TagConfigLimits.secToMinRounded(
                    data.flexible.defaultDurationSec!,
                  ),
                  min: TagConfigLimits.focusMinMin,
                  max: TagConfigLimits.focusMaxMin,
                  step: TagConfigLimits.focusStepMin,
                )) &&
      reminderEnabled == (data.flexible.reminderEnabled ?? true) &&
      reminderIntervalMin ==
          TagConfigLimits.snapToGrid(
            data.flexible.reminderIntervalMin ?? 25,
            min: TagConfigLimits.reminderMinMinutes,
            max: TagConfigLimits.reminderMaxMinutes,
            step: TagConfigLimits.reminderStepMinutes,
          );
  }

  TagModeConfigPomodoro pomodoroInput() => TagModeConfigPomodoro(
    focusDurationSec: TagConfigLimits.minToSec(focusMin),
    shortBreakDurationSec: TagConfigLimits.minToSec(shortBreakMin),
    longBreakDurationSec: TagConfigLimits.minToSec(longBreakMin),
    totalCycles: totalCycles,
    autoStartBreak: autoStartBreak,
    autoStartFocus: autoStartFocus,
  );

  TagModeConfigFlexible flexibleInput() => TagModeConfigFlexible(
    defaultDurationSec: defaultDurationMin == null
        ? null
        : TagConfigLimits.minToSec(defaultDurationMin!),
    reminderEnabled: reminderEnabled,
    reminderIntervalMin: reminderIntervalMin,
  );

  UpdateTagInput updateInput(String id) => UpdateTagInput(
    id: id,
    name: tagName.trim(),
    pomodoro: pomodoroInput(),
    flexible: flexibleInput(),
  );

  /// Baseline after a successful save (dirty check without refetching the form).
  TagFormData toPersistedBaseline(TagFormData previous) {
    final pom = pomodoroInput();
    final flex = flexibleInput();
    return TagFormData(
      tag: Tag(
        id: previous.tag.id,
        name: tagName,
        sortOrder: previous.tag.sortOrder,
        createdAtUtcMs: previous.tag.createdAtUtcMs,
        updatedAtUtcMs: previous.tag.updatedAtUtcMs,
      ),
      pomodoro: TagModeConfig(
        id: previous.pomodoro.id,
        tagId: previous.tag.id,
        mode: TimerMode.pomodoro,
        updatedAtUtcMs: previous.pomodoro.updatedAtUtcMs,
        focusDurationSec: pom.focusDurationSec,
        shortBreakDurationSec: pom.shortBreakDurationSec,
        longBreakDurationSec: pom.longBreakDurationSec,
        totalCycles: pom.totalCycles,
        autoStartBreak: pom.autoStartBreak,
        autoStartFocus: pom.autoStartFocus,
      ),
      flexible: TagModeConfig(
        id: previous.flexible.id,
        tagId: previous.tag.id,
        mode: TimerMode.flexible,
        updatedAtUtcMs: previous.flexible.updatedAtUtcMs,
        defaultDurationSec: flex.defaultDurationSec,
        reminderEnabled: flex.reminderEnabled,
        reminderIntervalMin: flex.reminderIntervalMin,
      ),
    );
  }
}