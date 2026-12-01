import 'package:flutter/material.dart';

import '../models/agenda_item.dart';
import '../utils/dates.dart';

/// Course-coloured card for a class. Used on Today (horizontal row),
/// Calendar and Timetable.
class ClassCard extends StatelessWidget {
  const ClassCard({
    super.key,
    required this.item,
    this.onTap,
    this.onToggle,
    this.width,
  });

  final AgendaItem item;
  final VoidCallback? onTap;

  /// Marks the class attended. Hidden when null (e.g. Timetable).
  final VoidCallback? onToggle;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final color = item.courseColor ?? scheme.primary;
    final start = item.start;
    final end = item.end;

    return SizedBox(
      width: width,
      child: Card(
        color: color.withValues(alpha: item.done ? 0.06 : 0.12),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (start != null && end != null)
                        Text(
                          '${formatTime(start)}–${formatTime(end)}',
                          style: text.labelLarge?.copyWith(color: color),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        item.title,
                        style: text.titleMedium?.copyWith(
                          color: item.done ? scheme.outline : scheme.onSurface,
                        ),
                      ),
                      if (item.subtitle.isNotEmpty)
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      if (item.note.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 15,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                item.note.replaceFirst('Room ', ''),
                                overflow: TextOverflow.ellipsis,
                                style: text.labelMedium?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (onToggle != null)
                  IconButton(
                    tooltip: item.done ? 'Mark not attended' : 'Mark attended',
                    onPressed: onToggle,
                    icon: Icon(
                      item.done
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: item.done ? color : scheme.outline,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
