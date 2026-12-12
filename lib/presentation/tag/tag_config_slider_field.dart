import 'package:flutter/material.dart';
import 'package:pomodoro_app/domain/tag/tag_config_limits.dart';

class TagConfigSliderField extends StatelessWidget {
  const TagConfigSliderField({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.suffix,
    required this.onChanged,
    this.onChangeEnd,
    super.key,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final String suffix;
  final ValueChanged<int>? onChanged;
  final ValueChanged<int>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final divisions = ((max - min) / step).round();
    final enabled = onChanged != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        label: label,
        value: '$value $suffix',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Text(
                  '$value $suffix',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 8,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 0),
                overlayShape: SliderComponentShape.noOverlay,
                tickMarkShape: SliderTickMarkShape.noTickMark,
              ),
              child: Slider(
                value: value.toDouble(),
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: divisions,
                label: '$value $suffix',
                onChanged: enabled
                    ? (d) {
                        final v = TagConfigLimits.snapToGrid(
                          d.round(),
                          min: min,
                          max: max,
                          step: step,
                        );
                        onChanged!(v);
                      }
                    : null,
                onChangeEnd: enabled && onChangeEnd != null
                    ? (d) {
                        final v = TagConfigLimits.snapToGrid(
                          d.round(),
                          min: min,
                          max: max,
                          step: step,
                        );
                        onChangeEnd!(v);
                      }
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}