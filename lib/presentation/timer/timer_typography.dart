import 'package:flutter/material.dart';

/// Tabular timer digits for hero readouts (MASTER / DESIGN.md).
TextStyle timerHeroTextStyle(BuildContext context) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  return theme.textTheme.displayMedium!.copyWith(
    fontWeight: FontWeight.w600,
    color: scheme.onSurface,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}