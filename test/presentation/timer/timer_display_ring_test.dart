import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/app/theme/app_theme.dart';
import 'package:pomodoro_app/domain/common/enums.dart';
import 'package:pomodoro_app/presentation/timer/widgets/timer_display_ring.dart';

Finder ringCustomPaint() {
  return find.descendant(
    of: find.byType(TimerDisplayRing),
    matching: find.byType(CustomPaint),
  );
}

void main() {
  group('TimerDisplayRing', () {
    testWidgets('countdown shows ring via CustomPaint', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemeData.light(),
          home: const TimerDisplayRing(
            displaySec: 60,
            isCountdown: true,
            plannedSec: 120,
            segmentType: SegmentType.shortRest,
          ),
        ),
      );
      await tester.pump();

      expect(ringCustomPaint(), findsOneWidget);
      expect(find.text('01:00'), findsOneWidget);
    });

    testWidgets('count-up flexible session shows indeterminate ring', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemeData.light(),
          home: const TimerDisplayRing(
            displaySec: 90,
            isCountdown: false,
            segmentType: SegmentType.flexible,
          ),
        ),
      );
      await tester.pump();

      expect(ringCustomPaint(), findsOneWidget);
      expect(find.text('01:30'), findsOneWidget);
    });

    testWidgets('hide ring when showRing is false', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: TimerDisplayRing(
            displaySec: 3,
            isCountdown: true,
            plannedSec: 3,
            showRing: false,
            segmentType: SegmentType.focus,
          ),
        ),
      );

      expect(ringCustomPaint(), findsNothing);
      expect(find.text('00:03'), findsOneWidget);
    });
  });
}