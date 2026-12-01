import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/stats_service.dart';
import '../utils/dates.dart';

/// Minimal 7-bar chart. Values are labelled on top so the chart is readable
/// without axes; today's bar is highlighted.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.values,
    required this.color,
    this.format,
    this.height = 140,
  });

  final List<DayValue> values;
  final Color color;
  final String Function(int value)? format;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final maxValue = values.fold<int>(0, (m, v) => v.value > m ? v.value : m);
    final now = DateTime.now();
    String label(int v) => format?.call(v) ?? '$v';

    return Semantics(
      label: values
          .map((v) => '${DateFormat('EEEE').format(v.day)}: ${label(v.value)}')
          .join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final v in values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (v.value > 0)
                        FittedBox(
                          child: Text(
                            label(v.value),
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: maxValue == 0 ? 0 : v.value / maxValue,
                        ),
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeOutCubic,
                        builder: (context, f, _) => Container(
                          height: 4 + f * (height - 48),
                          decoration: BoxDecoration(
                            color: isSameDay(v.day, now)
                                ? color
                                : color.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        DateFormat('E').format(v.day).substring(0, 2),
                        style: text.labelSmall?.copyWith(
                          fontWeight: isSameDay(v.day, now)
                              ? FontWeight.w800
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
