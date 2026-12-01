import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/course.dart';
import '../services/planner.dart';
import '../utils/dates.dart';

/// Compact row in "Your priorities": coloured dot, title, due and duration.
class PriorityTile extends StatelessWidget {
  const PriorityTile({
    super.key,
    required this.scored,
    required this.now,
    this.course,
    this.onTap,
    this.onFocus,
  });

  final ScoredTask scored;
  final DateTime now;
  final Course? course;
  final VoidCallback? onTap;
  final VoidCallback? onFocus;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final t = scored.task;
    final dot = colors.urgency(scored.urgency);
    final urgencyLabel = switch (scored.urgency) {
      Urgency.doFirst => 'Do first',
      Urgency.next => 'Next',
      Urgency.later => 'Later',
    };
    final due = t.deadline == null
        ? 'No deadline'
        : formatDue(t.deadline!, now);
    final overdue = t.isOverdue(now);

    return Semantics(
      label:
          '$urgencyLabel: ${t.title}, $due, ${formatDuration(t.estimatedMinutes)}',
      button: true,
      excludeSemantics: true,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.only(left: 16, right: 4),
        leading: Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        minLeadingWidth: 14,
        title: Text(t.title, style: text.titleSmall),
        subtitle: Text(
          [
            if (course != null) course!.code,
            due,
            formatDuration(t.estimatedMinutes),
          ].join(' · '),
          style: text.bodySmall?.copyWith(
            color: overdue ? scheme.error : scheme.onSurfaceVariant,
            fontWeight: overdue ? FontWeight.w700 : null,
          ),
        ),
        trailing: onFocus == null
            ? null
            : IconButton(
                tooltip: 'Focus on ${t.title}',
                icon: const Icon(Icons.play_circle_outline_rounded),
                onPressed: onFocus,
              ),
      ),
    );
  }
}
