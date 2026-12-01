import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../models/agenda_item.dart';
import '../utils/dates.dart';
import '../widgets/class_card.dart';
import '../widgets/empty_state.dart';

/// Weekly class timetable, grouped by day.
class TimetableScreen extends StatelessWidget {
  const TimetableScreen({super.key, this.embedded = false});

  /// True inside the Courses tab: no app bar or own add button.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final classes = store.classes;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final today = DateTime.now().weekday;

    final Widget body = classes.isEmpty
        ? EmptyState(
            icon: Icons.view_week_rounded,
            title: 'No classes yet',
            message:
                'Add your weekly classes. They will appear on Today automatically.',
            actionLabel: 'Add class',
            onAction: () => Routes.classForm(context),
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              for (var d = 1; d <= 7; d++)
                if (classes.any((c) => c.weekday == d)) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 16, 0, 8),
                    child: Text(
                      d == today
                          ? '${weekdayNames[d - 1]} · Today'
                          : weekdayNames[d - 1],
                      style: text.titleSmall?.copyWith(
                        color: d == today
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  for (final c in classes.where((c) => c.weekday == d))
                    Builder(
                      builder: (context) {
                        final course = store.course(c.courseId);
                        final day = DateTime.now();
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ClassCard(
                            item: AgendaItem(
                              kind: AgendaKind.classSession,
                              sourceId: c.id,
                              title: course?.code ?? 'Class',
                              subtitle: course?.name ?? '',
                              start: atMinutes(day, c.startMinutes),
                              durationMinutes: c.durationMinutes,
                              courseColor: course?.color,
                              note: c.room,
                            ),
                            onTap: () => Routes.classForm(context, item: c),
                          ),
                        );
                      },
                    ),
                ],
            ],
          );
    if (embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Timetable')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Routes.classForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Class'),
      ),
      body: body,
    );
  }
}
