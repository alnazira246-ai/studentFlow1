import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/agenda_item.dart';
import '../models/course.dart';
import '../models/enums.dart';
import '../models/task.dart';
import '../utils/dates.dart';

/// Row in the Tasks list, same style as the Today plan rows:
/// tick, course colour bar, title, one line of details, priority dot.
class TaskTile extends StatelessWidget {
  const TaskTile({
    super.key,
    required this.task,
    required this.now,
    this.course,
    this.onTap,
    this.onToggle,
  });

  final Task task;
  final DateTime now;
  final Course? course;
  final VoidCallback? onTap;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final done = task.isCompleted;
    final overdue = task.isOverdue(now);
    final accent =
        course?.color ??
        colors.kind(
          task.kind == TaskKind.assignment
              ? AgendaKind.assignment
              : AgendaKind.task,
        );
    final deadline = task.deadline;

    final details = [
      if (done && task.completedAt != null)
        'Done ${formatShortDate(task.completedAt!)}'
      else if (deadline != null && !done)
        formatDue(deadline, now),
      if (course != null) course!.code,
      if (task.status == TaskStatus.inProgress) 'In progress',
      formatDuration(task.estimatedMinutes),
    ].join(' · ');

    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 16, 10),
          child: Row(
            children: [
              Checkbox(
                value: done,
                onChanged: onToggle == null ? null : (_) => onToggle!(),
                shape: const CircleBorder(),
                semanticLabel: done
                    ? 'Reopen ${task.title}'
                    : 'Complete ${task.title}',
              ),
              Container(
                width: 4,
                height: 36,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: done ? 0.35 : 1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            task.title,
                            style: text.titleSmall?.copyWith(
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: done ? scheme.outline : scheme.onSurface,
                            ),
                          ),
                        ),
                        if (task.recurrence != Recurrence.none) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.repeat_rounded,
                            size: 14,
                            color: scheme.onSurfaceVariant,
                            semanticLabel: task.recurrence.label,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(
                        color: overdue ? scheme.error : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (!done) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: '${task.priority.label} priority',
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: colors.priority(task.priority),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
