import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/app/timer_providers.dart';
import 'package:pomodoro_app/application/tag/tag_use_cases.dart';
import 'package:pomodoro_app/application/timer/session_runtime_context.dart';
import 'package:pomodoro_app/application/timer/timer_occupancy.dart';
import 'package:pomodoro_app/data/repositories/session_repository.dart';
import 'package:pomodoro_app/data/repositories/tag_repository.dart';
import 'package:pomodoro_app/domain/common/enums.dart' as enums;
import 'package:pomodoro_app/domain/tag/tag.dart';
import 'package:pomodoro_app/domain/tag/tag_form_data.dart';
import 'package:pomodoro_app/domain/tag/tag_mode_config.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';
import 'package:pomodoro_app/l10n/app_localizations_en.dart';
import 'package:pomodoro_app/presentation/shared/phosphor_icon_data.dart';
import 'package:pomodoro_app/presentation/tag/tag_providers.dart';
import 'package:pomodoro_app/presentation/shared/fluid_overscroll.dart';
import 'package:pomodoro_app/presentation/timer/timer_providers.dart';
import 'package:pomodoro_app/presentation/timer/timer_ui_state.dart';
import 'package:pomodoro_app/presentation/timer/widgets/mode_selector.dart';
import 'package:pomodoro_app/presentation/timer/widgets/tag_picker_field.dart';
import 'package:pomodoro_app/presentation/timer/widgets/tag_select_sheet.dart';

import '../../data/test_database.dart';

class _TestTimerUi extends TimerUiNotifier {
  @override
  TimerUiState build() => const TimerUiState(selectedTagId: 'a');
}

TagFormData _formDataFor(Tag tag) {
  return TagFormData(
    tag: tag,
    pomodoro: TagModeConfig(
      id: 'p-${tag.id}',
      tagId: tag.id,
      mode: enums.TimerMode.pomodoro,
      updatedAtUtcMs: 1,
      focusDurationSec: 1500,
      shortBreakDurationSec: 300,
      longBreakDurationSec: 900,
      totalCycles: 4,
    ),
    flexible: TagModeConfig(
      id: 'f-${tag.id}',
      tagId: tag.id,
      mode: enums.TimerMode.flexible,
      updatedAtUtcMs: 1,
    ),
  );
}

void main() {
  group('tagSelectPanelLinearProgressFromDrag', () {
    test('downward drag reduces progress', () {
      expect(
        tagSelectPanelLinearProgressFromDrag(
          current: 1,
          deltaDy: 52,
          sheetHeight: 520,
        ),
        closeTo(0.9, 0.001),
      );
    });

    test('clamps below 0 and allows pull past fully open', () {
      expect(
        tagSelectPanelLinearProgressFromDrag(
          current: 0.1,
          deltaDy: 400,
          sheetHeight: 200,
        ),
        0,
      );
      expect(
        tagSelectPanelLinearProgressFromDrag(
          current: 0.9,
          deltaDy: -400,
          sheetHeight: 200,
        ),
        2.9,
      );
    });
  });

  testWidgets('tag sheet hosts mode tabs, config sliders, and tag list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final db = await openTestDatabase();
    addTearDown(db.close);
    final tags = [
      Tag(
        id: 'a',
        name: 'Deep Work',
        sortOrder: 0,
        createdAtUtcMs: 1,
        updatedAtUtcMs: 1,
      ),
      Tag(
        id: 'b',
        name: 'General',
        sortOrder: 1,
        createdAtUtcMs: 1,
        updatedAtUtcMs: 1,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          timerTagListProvider.overrideWith((ref) => Stream.value(tags)),
          timerUiProvider.overrideWith(_TestTimerUi.new),
          selectedTagConfigProvider.overrideWith((ref) async => null),
          timerOccupancyProvider.overrideWith(
            (ref) => TimerOccupancy(
              context: SessionRuntimeContext(),
              currentPhase: () => enums.EnginePhase.idle,
              sessionRepository: DriftSessionRepository(db),
            ),
          ),
          tagMutationBlockedProvider.overrideWith((ref) => Stream.value(false)),
          tagUseCasesProvider.overrideWith(
            (ref) => TagUseCases(
              tagRepository: DriftTagRepository(db),
              tagMutationGuard: ref.watch(tagMutationGuardProvider),
            ),
          ),
          tagFormProvider.overrideWith((ref, id) async {
            final tag = tags.firstWhere((t) => t.id == id);
            return _formDataFor(tag);
          }),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TagPickerField(enabled: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Flexible'), findsNothing);

    await tester.tap(find.byType(TagPickerField));
    await tester.pumpAndSettle();

    expect(find.text('Select a tag'), findsNothing);
    expect(find.text('Manage tags'), findsNothing);
    expect(find.text('Pomodoro'), findsWidgets);
    expect(find.text('Flexible'), findsOneWidget);
    expect(find.text('Deep Work'), findsWidgets);
    expect(find.text('Focus duration'), findsOneWidget);
    expect(find.byType(Slider), findsWidgets);

    final viewportH =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    final sheetSurface = find.ancestor(
      of: find.byType(ModeSelector),
      matching: find.byType(Material),
    );
    final panel = tester.getSize(sheetSurface.last);
    expect(
      panel.height,
      closeTo(viewportH * kTagSelectSheetMinHeightFraction, 1),
    );
    expect(
      panel.height,
      lessThanOrEqualTo(viewportH * kTagSelectSheetMaxHeightFraction + 1),
    );

    await tester.scrollUntilVisible(
      find.text('Deep Work').last,
      48,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.drag(find.text('Deep Work').last, const Offset(-120, 0));
    await tester.pumpAndSettle();

    expect(find.byIcon(PresentationPhosphorIcons.pencilSimple), findsNothing);
    expect(find.byIcon(PresentationPhosphorIcons.trashSimple), findsOneWidget);
  });

  testWidgets('new tag dialog shows error when name already exists', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);

    final db = await openTestDatabase();
    addTearDown(db.close);
    final tags = [
      Tag(
        id: 'a',
        name: 'Deep Work',
        sortOrder: 0,
        createdAtUtcMs: 1,
        updatedAtUtcMs: 1,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          timerTagListProvider.overrideWith((ref) => Stream.value(tags)),
          timerUiProvider.overrideWith(_TestTimerUi.new),
          selectedTagConfigProvider.overrideWith((ref) async => null),
          timerOccupancyProvider.overrideWith(
            (ref) => TimerOccupancy(
              context: SessionRuntimeContext(),
              currentPhase: () => enums.EnginePhase.idle,
              sessionRepository: DriftSessionRepository(db),
            ),
          ),
          tagMutationBlockedProvider.overrideWith((ref) => Stream.value(false)),
          tagUseCasesProvider.overrideWith(
            (ref) => TagUseCases(
              tagRepository: DriftTagRepository(db),
              tagMutationGuard: ref.watch(tagMutationGuardProvider),
            ),
          ),
          tagFormProvider.overrideWith((ref, id) async {
            final tag = tags.firstWhere((t) => t.id == id);
            return _formDataFor(tag);
          }),
        ],
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: TagPickerField(enabled: true)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TagPickerField));
    await tester.pumpAndSettle();

    final l10n = AppLocalizationsEn();
    await tester.tap(find.byTooltip(l10n.newTagTooltip));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'General');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, l10n.saveUpper));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text(l10n.errorTagNameDuplicate), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}