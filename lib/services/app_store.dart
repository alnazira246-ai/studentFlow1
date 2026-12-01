import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/agenda_item.dart';
import '../models/class_schedule.dart';
import '../models/course.dart';
import '../models/enums.dart';
import '../models/exam.dart';
import '../models/student.dart';
import '../models/study_session.dart';
import '../models/task.dart';
import '../repositories/app_repository.dart';
import '../repositories/local_store.dart';
import '../utils/dates.dart';
import 'notification_service.dart';
import 'planner.dart';
import 'reminder_planner.dart';
import 'sample_data.dart';
import 'stats_service.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

/// Single source of app state. Widgets read from it and call its methods;
/// it persists through [AppRepository] and keeps reminders in sync.
class AppStore extends ChangeNotifier {
  AppStore({LocalStore? store, NotificationService? notifications})
    : _store = store ?? LocalStore(),
      notifications = notifications ?? NotificationService();

  final LocalStore _store;
  final NotificationService notifications;
  late final AppRepository repo = AppRepository(_store);

  Student student = SampleData.student;
  ThemeMode themeMode = ThemeMode.system;
  bool remindersEnabled = false;

  Timer? _reminderDebounce;

  // --- lifecycle ---------------------------------------------------------

  Future<void> init() async {
    await _store.open();
    repo.loadAll();
    if (_store.readMeta('seeded') == null) {
      await SampleData.seed(repo, DateTime.now());
      await _store.writeMeta('seeded', 'yes');
      repo.loadAll();
    }
    final s = _store.readMeta('student');
    if (s != null) {
      student = Student.fromJson(jsonDecode(s) as Map<String, dynamic>);
    }
    themeMode =
        ThemeMode.values.asNameMap()[_store.readMeta('theme')] ??
        ThemeMode.system;
    remindersEnabled = _store.readMeta('reminders') == 'on';
    await notifications.init();
    _syncReminders();
  }

  void _changed() {
    notifyListeners();
    _reminderDebounce?.cancel();
    _reminderDebounce = Timer(
      const Duration(milliseconds: 500),
      _syncReminders,
    );
  }

  @override
  void dispose() {
    _reminderDebounce?.cancel();
    super.dispose();
  }

  // --- derived data ------------------------------------------------------

  List<Course> get courses =>
      [...repo.courses.all]..sort((a, b) => a.code.compareTo(b.code));
  List<Task> get tasks => repo.tasks.all;
  List<ClassSchedule> get classes => [...repo.classes.all]
    ..sort(
      (a, b) => a.weekday != b.weekday
          ? a.weekday.compareTo(b.weekday)
          : a.startMinutes.compareTo(b.startMinutes),
    );
  List<Exam> get exams =>
      [...repo.exams.all]..sort((a, b) => a.dateTime.compareTo(b.dateTime));
  List<StudySession> get sessions => repo.sessions.all;

  Course? course(String? id) => repo.courses.byId(id);
  Task? task(String? id) => repo.tasks.byId(id);

  Planner get planner => Planner(
    courses: repo.courses.all,
    tasks: repo.tasks.all,
    classes: repo.classes.all,
    exams: repo.exams.all,
    sessions: repo.sessions.all,
  );

  WeeklyStats weeklyStats(DateTime now) => StatsService.compute(
    now: now,
    tasks: repo.tasks.all,
    classes: repo.classes.all,
    sessions: repo.sessions.all,
  );

  // --- student & settings ------------------------------------------------

  Future<void> updateStudent(Student s) async {
    student = s;
    await _store.writeMeta('student', jsonEncode(s.toJson()));
    _changed();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    await _store.writeMeta('theme', mode.name);
    notifyListeners();
  }

  /// Turns reminders on (asking the OS for permission) or off.
  /// Returns the resulting state.
  Future<bool> setRemindersEnabled(bool on) async {
    if (on) on = await notifications.requestPermission();
    remindersEnabled = on;
    await _store.writeMeta('reminders', on ? 'on' : 'off');
    notifyListeners();
    await _syncReminders();
    return on;
  }

  Future<void> _syncReminders() async {
    if (!remindersEnabled) {
      await notifications.cancelAll();
      return;
    }
    await notifications.replaceAll(
      ReminderPlanner.build(
        now: DateTime.now(),
        courses: repo.courses.all,
        tasks: repo.tasks.all,
        classes: repo.classes.all,
        exams: repo.exams.all,
        sessions: repo.sessions.all,
      ),
    );
  }

  /// Wipes everything and reloads the demo data.
  Future<void> resetToSampleData() async {
    await _store.clearAll();
    await SampleData.seed(repo, DateTime.now());
    await _store.writeMeta('seeded', 'yes');
    repo.loadAll();
    student = SampleData.student;
    _changed();
  }

  /// Wipes everything and starts with an empty app.
  Future<void> clearAllData() async {
    await _store.clearAll();
    await _store.writeMeta('seeded', 'yes');
    await _store.writeMeta('student', jsonEncode(student.toJson()));
    repo.loadAll();
    _changed();
  }

  // --- courses -------------------------------------------------------------

  Future<void> saveCourse(Course c) async {
    await repo.courses.save(c);
    _changed();
  }

  /// Deletes a course with its classes and exams. Tasks and study sessions
  /// are kept but unlinked, so no personal work is lost.
  Future<void> deleteCourse(String id) async {
    for (final c in repo.classes.all.where((c) => c.courseId == id).toList()) {
      await repo.classes.remove(c.id);
    }
    for (final e in repo.exams.all.where((e) => e.courseId == id).toList()) {
      await repo.exams.remove(e.id);
    }
    for (final t in repo.tasks.all.where((t) => t.courseId == id).toList()) {
      await repo.tasks.save(t.copyWith(clearCourse: true));
    }
    for (final s in repo.sessions.all.where((s) => s.courseId == id).toList()) {
      await repo.sessions.save(s.copyWith(clearCourse: true));
    }
    await repo.courses.remove(id);
    _changed();
  }

  // --- tasks -------------------------------------------------------------

  Future<void> saveTask(Task t) async {
    await repo.tasks.save(t);
    _changed();
  }

  Future<void> deleteTask(String id) async {
    await repo.tasks.remove(id);
    _changed();
  }

  /// Completes or re-opens a task.
  ///
  /// Recurring tasks: completing stores a finished copy (so statistics keep
  /// the history) and moves the original's deadline to the next occurrence.
  Future<void> setTaskCompleted(Task t, bool completed) async {
    final now = DateTime.now();
    if (!completed) {
      await repo.tasks.save(
        t.copyWith(status: TaskStatus.inProgress, clearCompletedAt: true),
      );
    } else if (t.recurrence != Recurrence.none && t.deadline != null) {
      await repo.tasks.save(
        t.copyWith(
          id: newId(),
          status: TaskStatus.completed,
          completedAt: now,
          recurrence: Recurrence.none,
        ),
      );
      final step = t.recurrence == Recurrence.daily ? 1 : 7;
      var next = t.deadline!;
      do {
        next = next.add(Duration(days: step));
      } while (next.isBefore(now));
      await repo.tasks.save(
        t.copyWith(
          deadline: next,
          status: TaskStatus.notStarted,
          clearCompletedAt: true,
        ),
      );
    } else {
      await repo.tasks.save(
        t.copyWith(status: TaskStatus.completed, completedAt: now),
      );
    }
    _changed();
  }

  // --- classes -----------------------------------------------------------

  Future<void> saveClass(ClassSchedule c) async {
    await repo.classes.save(c);
    _changed();
  }

  Future<void> deleteClass(String id) async {
    await repo.classes.remove(id);
    _changed();
  }

  // --- exams -------------------------------------------------------------

  Future<void> saveExam(Exam e) async {
    await repo.exams.save(e);
    _changed();
  }

  Future<void> deleteExam(String id) async {
    await repo.exams.remove(id);
    _changed();
  }

  // --- study sessions ----------------------------------------------------

  Future<void> saveSession(StudySession s) async {
    await repo.sessions.save(s);
    _changed();
  }

  Future<void> deleteSession(String id) async {
    await repo.sessions.remove(id);
    _changed();
  }

  /// Called by the focus timer when a work block finishes.
  Future<void> recordFocusSession({
    required String title,
    required int minutes,
    String? courseId,
    String? taskId,
    String? plannedSessionId,
  }) async {
    final planned = repo.sessions.byId(plannedSessionId);
    if (planned != null) {
      await repo.sessions.save(
        planned.copyWith(
          completed: true,
          actualMinutes: planned.actualMinutes + minutes,
        ),
      );
    } else {
      await repo.sessions.save(
        StudySession(
          id: newId(),
          title: title,
          courseId: courseId,
          taskId: taskId,
          start: DateTime.now().subtract(Duration(minutes: minutes)),
          plannedMinutes: minutes,
          actualMinutes: minutes,
          completed: true,
          isFocus: true,
          reminder: false,
        ),
      );
    }
    final t = repo.tasks.byId(taskId);
    if (t != null && t.status == TaskStatus.notStarted) {
      await repo.tasks.save(t.copyWith(status: TaskStatus.inProgress));
    }
    _changed();
  }

  // --- agenda checkbox ---------------------------------------------------

  /// Toggles the "done" state of any agenda row on [day].
  Future<void> toggleAgendaItem(AgendaItem item, DateTime day) async {
    final key = dayKey(day);
    Set<String> toggle(Set<String> s) =>
        s.contains(key) ? ({...s}..remove(key)) : {...s, key};

    switch (item.kind) {
      case AgendaKind.classSession:
        final c = repo.classes.byId(item.sourceId);
        if (c != null) {
          await repo.classes.save(
            c.copyWith(attendedDays: toggle(c.attendedDays)),
          );
        }
      case AgendaKind.study:
        final s = repo.sessions.byId(item.sourceId);
        if (s != null) {
          await repo.sessions.save(s.copyWith(completed: !s.completed));
        }
      case AgendaKind.task:
      case AgendaKind.assignment:
        final t = repo.tasks.byId(item.sourceId);
        if (t != null) return setTaskCompleted(t, !t.isCompleted);
      case AgendaKind.exam:
        return;
    }
    _changed();
  }
}
