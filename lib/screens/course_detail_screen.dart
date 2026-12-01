import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../models/enums.dart';
import '../utils/dates.dart';
import '../widgets/exam_countdown_card.dart';
import '../widgets/section_header.dart';
import '../widgets/task_tile.dart';

/// Everything linked to one course: classes, tasks, exams, study time.
class CourseDetailScreen extends StatelessWidget {
  const CourseDetailScreen({super.key, required this.courseId});
  final String courseId;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final course = store.course(courseId);
    if (course == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Course not found')),
      );
    }
    final now = DateTime.now();
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final classes = store.classes.where((c) => c.courseId == courseId).toList();
    final tasks =
        store.tasks
            .where((t) => t.courseId == courseId && !t.isCompleted)
            .toList()
          ..sort(
            (a, b) => (a.deadline ?? DateTime(9999)).compareTo(
              b.deadline ?? DateTime(9999),
            ),
          );
    final exams = store.exams
        .where((e) => e.courseId == courseId && e.dateTime.isAfter(now))
        .toList();
    final studied = store.sessions
        .where((s) => s.courseId == courseId)
        .fold<int>(0, (sum, s) => sum + s.studiedMinutes);

    return Scaffold(
      appBar: AppBar(
        title: Text(course.code),
        actions: [
          IconButton(
            tooltip: 'Edit course',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Routes.courseForm(context, course: course),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Card(
            color: course.color.withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: course.color,
                    child: Icon(course.icon, color: Colors.white),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(course.name, style: text.titleMedium),
                        if (course.lecturer.isNotEmpty) Text(course.lecturer),
                        Text(
                          [
                            if (course.room.isNotEmpty) 'Room ${course.room}',
                            '${course.creditHours} credit hours',
                            '${formatDuration(studied)} studied',
                          ].join(' · '),
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SectionHeader(
            'Classes',
            actionLabel: 'Add',
            onAction: () => Routes.classForm(context, courseId: courseId),
          ),
          if (classes.isEmpty)
            const Text('No classes yet.')
          else
            Card(
              child: Column(
                children: [
                  for (final c in classes)
                    ListTile(
                      leading: const Icon(Icons.school_outlined),
                      title: Text(weekdayNames[c.weekday - 1]),
                      subtitle: Text(
                        '${formatMinutesOfDay(c.startMinutes)}–${formatMinutesOfDay(c.endMinutes)}${c.room.isEmpty ? '' : ' · Room ${c.room}'}',
                      ),
                      onTap: () => Routes.classForm(context, item: c),
                    ),
                ],
              ),
            ),
          SectionHeader(
            'Assignments and tasks',
            actionLabel: 'Add',
            onAction: () => Routes.taskForm(
              context,
              kind: TaskKind.assignment,
              courseId: courseId,
            ),
          ),
          if (tasks.isEmpty)
            const Text('Nothing pending.')
          else
            for (final t in tasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TaskTile(
                  task: t,
                  now: now,
                  onTap: () => Routes.taskForm(context, task: t),
                  onToggle: () => store.setTaskCompleted(t, true),
                ),
              ),
          SectionHeader(
            'Exams',
            actionLabel: 'Add',
            onAction: () => Routes.examForm(context, courseId: courseId),
          ),
          if (exams.isEmpty)
            const Text('No upcoming exams.')
          else
            for (final e in exams)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ExamCountdownCard(
                  exam: e,
                  course: course,
                  compact: true,
                  onTap: () => Routes.examForm(context, exam: e),
                ),
              ),
        ],
      ),
    );
  }
}
