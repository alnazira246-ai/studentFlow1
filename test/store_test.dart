import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:studentflow/models/agenda_item.dart';
import 'package:studentflow/models/class_schedule.dart';
import 'package:studentflow/models/enums.dart';
import 'package:studentflow/models/study_session.dart';
import 'package:studentflow/models/task.dart';
import 'package:studentflow/screens/tasks_screen.dart';
import 'package:studentflow/services/app_store.dart';
import 'package:studentflow/services/focus_controller.dart';
import 'package:studentflow/services/reminder_planner.dart';
import 'package:studentflow/utils/dates.dart';

import 'helpers/test_store.dart';

void main() {
  late String dir;
  late AppStore store;
  late FakeNotifications notes;

  setUp(() async {
    dir = newTempDir();
    notes = FakeNotifications();
    store = await openStore(dir, notifications: notes);
  });

  tearDown(() async {
    store.dispose();
    await Hive.close();
  });

  test('first launch seeds study-only sample data', () {
    expect(store.courses.map((c) => c.code),
        ['ACS 114', 'ENG 112', 'ICS 112', 'MAT 121']);
    expect(store.classes.length, 8);
    expect(store.exams.length, 4);
    expect(store.tasks.length, 10);
    expect(store.tasks.any((t) => t.title.contains('groceries')), isFalse);
    expect(store.student.name, 'Adam');
  });

  test('data survives an app restart', () async {
    final t = Task(id: newId(), title: 'Persist me', createdAt: DateTime.now());
    await store.saveTask(t);
    store.dispose();
    await Hive.close();
    store = await openStore(dir);
    expect(store.task(t.id)?.title, 'Persist me');
    // Not seeded twice.
    expect(store.courses.length, 4);
  });

  test('complete and reopen a task', () async {
    final t = store.tasks.firstWhere((t) => !t.isCompleted);
    await store.setTaskCompleted(t, true);
    expect(store.task(t.id)!.isCompleted, isTrue);
    expect(store.task(t.id)!.completedAt, isNotNull);
    await store.setTaskCompleted(store.task(t.id)!, false);
    expect(store.task(t.id)!.status, TaskStatus.inProgress);
    expect(store.task(t.id)!.completedAt, isNull);
  });

  test('weekly recurring task rolls forward and keeps history', () async {
    final due = DateTime.now().add(const Duration(hours: 2));
    final t = Task(
      id: newId(),
      title: 'Weekly quiz prep',
      deadline: due,
      recurrence: Recurrence.weekly,
      createdAt: DateTime.now(),
    );
    await store.saveTask(t);
    await store.setTaskCompleted(t, true);
    final next = store.task(t.id)!;
    expect(next.isCompleted, isFalse);
    expect(next.deadline, due.add(const Duration(days: 7)));
    final history = store.tasks.where((x) => x.title == 'Weekly quiz prep' && x.isCompleted);
    expect(history.length, 1);
  });

  test('deleting a course removes its classes and exams, keeps tasks', () async {
    final mat = store.courses.firstWhere((c) => c.code == 'MAT 121');
    final taskIds = store.tasks.where((t) => t.courseId == mat.id).map((t) => t.id).toList();
    expect(taskIds, isNotEmpty);
    await store.deleteCourse(mat.id);
    expect(store.course(mat.id), isNull);
    expect(store.classes.any((c) => c.courseId == mat.id), isFalse);
    expect(store.exams.any((e) => e.courseId == mat.id), isFalse);
    for (final id in taskIds) {
      expect(store.task(id), isNotNull);
      expect(store.task(id)!.courseId, isNull);
    }
  });

  test('ticking agenda items: class attendance and study sessions', () async {
    final now = DateTime.now();
    final c = ClassSchedule(id: newId(), courseId: store.courses.first.id, weekday: now.weekday, startMinutes: 60, endMinutes: 120);
    await store.saveClass(c);
    final classItem = store.planner.planToday(now).items.firstWhere((i) => i.sourceId == c.id);
    await store.toggleAgendaItem(classItem, now);
    expect(store.repo.classes.byId(c.id)!.attendedDays, contains(dayKey(now)));
    await store.toggleAgendaItem(classItem, now);
    expect(store.repo.classes.byId(c.id)!.attendedDays, isNot(contains(dayKey(now))));

    final s = StudySession(id: newId(), title: 'Revise', start: now, plannedMinutes: 30);
    await store.saveSession(s);
    await store.toggleAgendaItem(
        AgendaItem(kind: AgendaKind.study, sourceId: s.id, title: 'Revise'), now);
    expect(store.repo.sessions.byId(s.id)!.completed, isTrue);
  });

  test('focus session is recorded and moves the task to in progress', () async {
    final t = store.tasks.firstWhere((t) => t.status == TaskStatus.notStarted);
    final before = store.weeklyStats(DateTime.now()).focusSessions;
    await store.recordFocusSession(title: t.title, minutes: 25, taskId: t.id, courseId: t.courseId);
    expect(store.task(t.id)!.status, TaskStatus.inProgress);
    final stats = store.weeklyStats(DateTime.now());
    expect(stats.focusSessions, before + 1);
  });

  test('focus on a planned session completes it', () async {
    final s = StudySession(id: newId(), title: 'Planned', start: DateTime.now(), plannedMinutes: 45);
    await store.saveSession(s);
    await store.recordFocusSession(title: 'Planned', minutes: 25, plannedSessionId: s.id);
    final saved = store.repo.sessions.byId(s.id)!;
    expect(saved.completed, isTrue);
    expect(saved.actualMinutes, 25);
  });

  test('focus timer: start, pause, resume, short stop is not recorded', () async {
    final focus = FocusController(store);
    final sessionsBefore = store.sessions.length;
    focus.start(work: 25, rest: 5, title: 'Test');
    expect(focus.phase, FocusPhase.work);
    expect(focus.running, isTrue);
    focus.pause();
    expect(focus.running, isFalse);
    focus.resume();
    expect(focus.running, isTrue);
    await focus.stop();
    expect(focus.phase, FocusPhase.idle);
    expect(store.sessions.length, sessionsBefore);
    focus.dispose();
  });

  test('task filters and sorting', () {
    final now = DateTime.now();
    List<Task> run(TaskFilter f, {String? courseId, TaskSort sort = TaskSort.smart}) =>
        filterAndSortTasks(tasks: store.tasks, filter: f, sort: sort, now: now, planner: store.planner, courseId: courseId);

    expect(run(TaskFilter.overdue).map((t) => t.title), ['Essay outline']);
    expect(run(TaskFilter.completed).every((t) => t.isCompleted), isTrue);
    expect(run(TaskFilter.active).any((t) => t.isCompleted), isFalse);
    final eng = store.courses.firstWhere((c) => c.code == 'ENG 112');
    expect(run(TaskFilter.active, courseId: eng.id).every((t) => t.courseId == eng.id), isTrue);
    final byDeadline = run(TaskFilter.active, sort: TaskSort.deadline);
    for (var i = 1; i < byDeadline.length; i++) {
      final a = byDeadline[i - 1].deadline ?? DateTime(9999);
      final b = byDeadline[i].deadline ?? DateTime(9999);
      expect(a.isAfter(b), isFalse);
    }
    // Smart sort puts the overdue task first.
    expect(run(TaskFilter.active).first.title, 'Essay outline');
  });

  test('reminders: off by default, on after permission, capped and in range', () async {
    expect(store.remindersEnabled, isFalse);
    expect(await store.setRemindersEnabled(true), isTrue);
    final r = notes.scheduled;
    expect(r, isNotEmpty);
    expect(r.length, lessThanOrEqualTo(ReminderPlanner.maxReminders));
    final now = DateTime.now();
    expect(r.every((x) => x.at.isAfter(now.subtract(const Duration(minutes: 1)))), isTrue);
    expect(r.any((x) => x.type == ReminderType.classReminder), isTrue);
    expect(r.any((x) => x.type == ReminderType.exam), isTrue);
    await store.setRemindersEnabled(false);
    expect(notes.scheduled, isEmpty);
  });

  test('reminders stay off when permission is refused', () async {
    notes.permission = false;
    expect(await store.setRemindersEnabled(true), isFalse);
    expect(store.remindersEnabled, isFalse);
  });

  test('start fresh and reload sample data', () async {
    await store.clearAllData();
    expect(store.courses, isEmpty);
    expect(store.tasks, isEmpty);
    expect(store.planner.planToday(DateTime.now()).items, isEmpty);
    await store.resetToSampleData();
    expect(store.courses.length, 4);
  });

  test('calendar markers per day', () {
    final planner = store.planner;
    final monday = startOfWeek(DateTime.now());
    expect(planner.kindsOn(monday), contains(AgendaKind.classSession));
    final exam = store.exams.first;
    expect(planner.kindsOn(exam.dateTime), contains(AgendaKind.exam));
  });
}
