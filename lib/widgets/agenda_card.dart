import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/agenda_item.dart';
import '../utils/dates.dart';

/// One clean row of the day plan: time, title, one line of details, tick.
class AgendaCard extends StatelessWidget {
  const AgendaCard({super.key, required this.item, this.onTap, this.onToggle});

  final AgendaItem item;
  final VoidCallback? onTap;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final accent = item.courseColor ?? AppColors.of(context).kind(item.kind);
    final done = item.done;
    final overdue = item.note.startsWith('Overdue');

    final details = [
      if (overdue && !done)
        item.note
      else if (item.suggested)
        'Suggested'
      else
        item.kind.label,
      if (item.subtitle.isNotEmpty && item.subtitle != item.kind.label)
        item.subtitle,
      if (item.durationMinutes > 0) formatDuration(item.durationMinutes),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  child: Text(
                    item.start == null ? '' : formatTime(item.start!),
                    style: text.labelLarge?.copyWith(
                      color: done ? scheme.outline : scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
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
                      Text(
                        item.title,
                        style: text.titleSmall?.copyWith(
                          decoration: done ? TextDecoration.lineThrough : null,
                          color: done ? scheme.outline : scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        details,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: overdue && !done
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.checkable)
                  Checkbox(
                    value: done,
                    onChanged: onToggle == null ? null : (_) => onToggle!(),
                    shape: const CircleBorder(),
                    semanticLabel: done
                        ? 'Mark ${item.title} not done'
                        : 'Mark ${item.title} done',
                  )
                else
                  const SizedBox(width: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
