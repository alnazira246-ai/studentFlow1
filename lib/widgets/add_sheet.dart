import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/theme.dart';
import '../models/agenda_item.dart';
import '../models/enums.dart';

/// "What do you want to add?" sheet behind the + button.
Future<void> showAddSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) {
      final colors = AppColors.of(sheetContext);
      final options = [
        (
          AgendaKind.task,
          'Task',
          'Reading, revision or practice',
          () => Routes.taskForm(context),
        ),
        (
          AgendaKind.classSession,
          'Class',
          'Weekly timetable slot',
          () => Routes.classForm(context),
        ),
        (
          AgendaKind.assignment,
          'Assignment',
          'Coursework with a due date',
          () => Routes.taskForm(context, kind: TaskKind.assignment),
        ),
        (
          AgendaKind.exam,
          'Exam',
          'CAT, quiz, midterm or final',
          () => Routes.examForm(context),
        ),
        (
          AgendaKind.study,
          'Study Session',
          'Block time to revise',
          () => Routes.sessionForm(context),
        ),
        (
          null,
          'Course',
          'A unit you take this semester',
          () => Routes.courseForm(context),
        ),
      ];
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 12),
                child: Text(
                  'What do you want to add?',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.95,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final (kind, label, hint, open) in options)
                    Semantics(
                      button: true,
                      label: 'Add $label. $hint',
                      excludeSemantics: true,
                      child: Material(
                        color:
                            (kind == null
                                    ? Theme.of(sheetContext).colorScheme.primary
                                    : colors.kind(kind))
                                .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            open();
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  kind?.icon ?? Icons.menu_book_rounded,
                                  color: kind == null
                                      ? Theme.of(
                                          sheetContext,
                                        ).colorScheme.primary
                                      : colors.kind(kind),
                                  size: 30,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(
                                    sheetContext,
                                  ).textTheme.labelLarge,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
