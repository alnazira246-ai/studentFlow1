import 'package:flutter_test/flutter_test.dart';
import 'package:studentflow/models/class_schedule.dart';
import 'package:studentflow/models/course.dart';
import 'package:studentflow/models/enums.dart';
import 'package:studentflow/models/study_session.dart';
import 'package:studentflow/models/task.dart';
import 'package:studentflow/services/planner.dart';
import 'package:studentflow/services/stats_service.dart';

void main() {
  // Monday 5 Oct 2026, 07:00.
  final now = DateTime(2026, 10, 5, 7);
  const course = Course(
    id: 'c',
    code: 'MAT 121',
    name: 'Calc',
    colorValue: 0xFF000000,
  );

  Task task(
    String id, {
    DateTime? due,
    Priority p = Priority.medium,
    int min = 30,
  }) => Task(
    id: id,
    title: id,
    deadline: due,
    priority: p,
    estimatedMinutes: min,
    createdAt: now,
  );

  Planner planner({
    List<Task> tasks = const [],
    List<ClassSchedule> classes = const [],
  }) => Planner(
    courses: [course],
    tasks: tasks,
    classes: classes,
    exams: const [],
    sessions: const [],
  );

  test('overdue and urgent high-priority tasks score highest', () {
    final p = planner(
      tasks: [
        task('later', due: now.add(const Duration(days: 10)), p: Priority.low),
        task(
          'tomorrow',
          due: now.add(const Duration(days: 1)),
          p: Priority.high,
          min: 60,
        ),
        task('overdue', due: now.subtract(const Duration(hours: 2))),
      ],
    );
    final ranked = p.priorities(now).map((s) => s.task.id).toList();
    expect(ranked, ['overdue', 'tomorrow', 'later']);
    expect(p.priorities(now).first.urgency, Urgency.doFirst);
    expect(p.priorities(now).last.urgency, Urgency.later);
  });

  test('suggested tasks go into free gaps, not over classes', () {
    final p = planner(
      tasks: [
        task(
          'big',
          due: now.add(const Duration(days: 1)),
          p: Priority.high,
          min: 90,
        ),
      ],
      classes: const [
        ClassSchedule(
          id: 'k',
          courseId: 'c',
          weekday: 1,
          startMinutes: 7 * 60 + 30,
          endMinutes: 10 * 60,
        ),
      ],
    );
    final plan = p.planToday(now);
    final suggested = plan.items.firstWhere((i) => i.suggested);
    // 07:00–07:30 is too short for 90 min, so it lands right after class.
    expect(suggested.start, DateTime(2026, 10, 5, 10));
    expect(plan.freeMinutes, 30 + (22 * 60 - 10 * 60));
  });

  test('completion counts done items', () {
    final p = planner(
      classes: [
        ClassSchedule(
          id: 'k',
          courseId: 'c',
          weekday: 1,
          startMinutes: 480,
          endMinutes: 600,
          attendedDays: {'2026-10-05'},
        ),
        const ClassSchedule(
          id: 'k2',
          courseId: 'c',
          weekday: 1,
          startMinutes: 700,
          endMinutes: 760,
        ),
      ],
    );
    expect(p.planToday(now).completion, 0.5);
  });

  test('weekly stats sum study minutes and completed tasks', () {
    final stats = StatsService.compute(
      now: DateTime(2026, 10, 5, 20),
      tasks: [
        task('a').copyWith(
          status: TaskStatus.completed,
          completedAt: DateTime(2026, 10, 4, 10),
        ),
        task('old').copyWith(
          status: TaskStatus.completed,
          completedAt: DateTime(2026, 9, 1),
        ),
      ],
      classes: const [],
      sessions: [
        StudySession(
          id: 's',
          title: 's',
          start: DateTime(2026, 10, 3, 9),
          plannedMinutes: 25,
          actualMinutes: 25,
          completed: true,
          isFocus: true,
        ),
      ],
    );
    expect(stats.tasksCompleted, 1);
    expect(stats.studyMinutes, 25);
    expect(stats.focusSessions, 1);
  });
}
