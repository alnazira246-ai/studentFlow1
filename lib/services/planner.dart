import 'dart:math' as math;

import '../models/agenda_item.dart';
import '../models/class_schedule.dart';
import '../models/course.dart';
import '../models/enums.dart';
import '../models/exam.dart';
import '../models/study_session.dart';
import '../models/task.dart';
import '../utils/dates.dart';

/// How urgent a task is, shown as 🔴 / 🟡 / 🟢 on the Today screen.
enum Urgency { doFirst, next, later }

class ScoredTask {
  const ScoredTask(this.task, this.score, this.urgency);
  final Task task;
  final int score;
  final Urgency urgency;
}

/// Result of planning one day.
class DayPlan {
  const DayPlan({
    required this.items,
    required this.freeMinutes,
    required this.priorities,
  });

  /// Chronological plan: fixed items + suggested task slots.
  final List<AgendaItem> items;

  /// Free time left today (inside the planning window, after "now"),
  /// before any suggested tasks are placed.
  final int freeMinutes;

  /// All unfinished tasks, most important first.
  final List<ScoredTask> priorities;

  int get doneCount => items.where((i) => i.checkable && i.done).length;
  int get checkableCount => items.where((i) => i.checkable).length;

  /// 0.0 – 1.0, or 0 when nothing is planned.
  double get completion => checkableCount == 0 ? 0 : doneCount / checkableCount;
}

/// Pure planning logic: turns stored data into what the student sees.
/// No Flutter widgets, no storage. Easy to unit test.
class Planner {
  Planner({
    required List<Course> courses,
    required this.tasks,
    required this.classes,
    required this.exams,
    required this.sessions,
  }) : _courses = {for (final c in courses) c.id: c};

  final Map<String, Course> _courses;
  final List<Task> tasks;
  final List<ClassSchedule> classes;
  final List<Exam> exams;
  final List<StudySession> sessions;

  /// The part of the day the planner may fill with suggested work.
  static const dayStartMinutes = 7 * 60; // 07:00
  static const dayEndMinutes = 22 * 60; // 22:00

  /// Break left after each suggested task so the day is not packed solid.
  static const breakAfterTask = 10;

  /// Never suggest more than this many tasks per day: the goal is a calm,
  /// realistic plan, not a wall of work.
  static const maxSuggestions = 3;

  Course? course(String? id) => id == null ? null : _courses[id];

  // ---------------------------------------------------------------------
  // PRIORITY SCORE
  //
  // Every unfinished task gets a score. Higher = do it sooner.
  //
  //   score = importance + urgency + momentum + fit
  //
  //   importance  High 30, Medium 20, Low 10            (priority × 10)
  //   urgency     overdue            +50
  //               due today          +40
  //               due tomorrow       +30
  //               due in 2–3 days    +20
  //               due in 4–7 days    +10
  //               later / no date      0
  //   momentum    already in progress +5  (finishing beats starting)
  //   fit         fits in today's free time  +5
  //               does not fit at all        -5
  //               short task (≤ 30 min)      +3  (quick win)
  //
  // Bands for the coloured dot:
  //   score ≥ 60 → 🔴 do first,  score ≥ 40 → 🟡 next,  else 🟢 later.
  //
  // Example: a High assignment due tomorrow, 60 min, enough free time
  //   = 30 + 30 + 0 + 5 = 65 → 🔴.
  // ---------------------------------------------------------------------
  ScoredTask score(Task t, DateTime now, int freeMinutes) {
    var s = t.priority.weight * 10;

    final deadline = t.deadline;
    if (deadline != null) {
      if (deadline.isBefore(now)) {
        s += 50;
      } else {
        final days = daysBetween(now, deadline);
        s += switch (days) {
          0 => 40,
          1 => 30,
          2 || 3 => 20,
          <= 7 => 10,
          _ => 0,
        };
      }
    }

    if (t.status == TaskStatus.inProgress) s += 5;
    s += t.estimatedMinutes <= freeMinutes ? 5 : -5;
    if (t.estimatedMinutes <= 30) s += 3;

    final urgency = s >= 60
        ? Urgency.doFirst
        : s >= 40
        ? Urgency.next
        : Urgency.later;
    return ScoredTask(t, s, urgency);
  }

  /// Unfinished tasks sorted by score, then by earliest deadline.
  List<ScoredTask> priorities(DateTime now, {int? freeMinutes}) {
    final free =
        freeMinutes ??
        _freeGaps(
          now,
          _fixedItems(now),
          now,
        ).fold<int>(0, (sum, g) => sum + g.minutes);
    final list =
        tasks
            .where((t) => !t.isCompleted)
            .map((t) => score(t, now, free))
            .toList()
          ..sort((a, b) {
            final byScore = b.score.compareTo(a.score);
            if (byScore != 0) return byScore;
            final ad = a.task.deadline ?? DateTime(9999);
            final bd = b.task.deadline ?? DateTime(9999);
            return ad.compareTo(bd);
          });
    return list;
  }

  // ---------------------------------------------------------------------
  // DAILY SCHEDULING (greedy first-fit)
  //
  // 1. Collect today's fixed items: classes, exams and planned study
  //    sessions. These are "busy" blocks.
  // 2. Find the free gaps between them, inside 07:00–22:00 and starting no
  //    earlier than now (rounded up to the next quarter hour).
  // 3. Walk the priority list (highest score first). Put each task into the
  //    FIRST gap long enough for its whole estimated duration, then leave a
  //    10-minute break. Stop after 3 suggestions.
  // 4. Tasks that do not fit stay in "Your priorities" so nothing is hidden.
  //
  // Tasks completed today are shown at the time they were completed so the
  // day's completion percentage includes them.
  // ---------------------------------------------------------------------
  DayPlan planToday(DateTime now) {
    final fixed = _fixedItems(now);
    final gaps = _freeGaps(now, fixed, now);
    final freeMinutes = gaps.fold<int>(0, (sum, g) => sum + g.minutes);
    final ranked = priorities(now, freeMinutes: freeMinutes);

    final items = [...fixed];

    // Tasks finished today.
    for (final t in tasks) {
      final done = t.completedAt;
      if (t.isCompleted && done != null && isSameDay(done, now)) {
        items.add(_taskItem(t, now, start: done, done: true));
      }
    }

    // Suggested slots.
    var placed = 0;
    for (final st in ranked) {
      if (placed >= maxSuggestions) break;
      final need = st.task.estimatedMinutes;
      for (final gap in gaps) {
        if (gap.minutes >= need) {
          items.add(_taskItem(st.task, now, start: gap.start, suggested: true));
          gap.consume(need + breakAfterTask);
          placed++;
          break;
        }
      }
    }

    items.sort(_byStart);
    return DayPlan(items: items, freeMinutes: freeMinutes, priorities: ranked);
  }

  /// Everything on a calendar day: fixed items plus tasks due that day.
  List<AgendaItem> itemsOn(DateTime day, DateTime now) {
    final items = _fixedItems(day);
    for (final t in tasks) {
      final d = t.deadline;
      if (d != null && isSameDay(d, day)) {
        items.add(_taskItem(t, now, start: d, done: t.isCompleted));
      }
    }
    items.sort(_byStart);
    return items;
  }

  /// Which kinds of items exist on [day]; used for calendar dots.
  Set<AgendaKind> kindsOn(DateTime day) {
    final kinds = <AgendaKind>{};
    if (classes.any((c) => c.weekday == day.weekday)) {
      kinds.add(AgendaKind.classSession);
    }
    for (final t in tasks) {
      final d = t.deadline;
      if (d != null && isSameDay(d, day)) {
        kinds.add(
          t.kind == TaskKind.assignment
              ? AgendaKind.assignment
              : AgendaKind.task,
        );
      }
    }
    if (exams.any((e) => isSameDay(e.dateTime, day))) {
      kinds.add(AgendaKind.exam);
    }
    if (sessions.any((s) => !s.isFocus && isSameDay(s.start, day))) {
      kinds.add(AgendaKind.study);
    }
    return kinds;
  }

  /// Exams from now on, soonest first.
  List<Exam> upcomingExams(DateTime now) =>
      exams.where((e) => e.dateTime.isAfter(now)).toList()
        ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

  /// Unfinished tasks with a deadline in the next [days] days (or overdue).
  List<Task> upcomingDeadlines(DateTime now, {int days = 7}) {
    final limit = startOfDay(now).add(Duration(days: days + 1));
    return tasks
        .where(
          (t) =>
              !t.isCompleted &&
              t.deadline != null &&
              t.deadline!.isBefore(limit),
        )
        .toList()
      ..sort((a, b) => a.deadline!.compareTo(b.deadline!));
  }

  // --- helpers -----------------------------------------------------------

  static int _byStart(AgendaItem a, AgendaItem b) {
    final as = a.start ?? DateTime(0);
    final bs = b.start ?? DateTime(0);
    return as.compareTo(bs);
  }

  List<AgendaItem> _fixedItems(DateTime day) {
    final key = dayKey(day);
    final items = <AgendaItem>[];

    for (final c in classes.where((c) => c.weekday == day.weekday)) {
      final course = _courses[c.courseId];
      items.add(
        AgendaItem(
          kind: AgendaKind.classSession,
          sourceId: c.id,
          title: course?.code ?? 'Class',
          subtitle: course?.name ?? '',
          start: atMinutes(day, c.startMinutes),
          durationMinutes: c.durationMinutes,
          done: c.attendedDays.contains(key),
          courseColor: course?.color,
          note: c.room.isEmpty ? '' : 'Room ${c.room}',
          hasReminder: true,
        ),
      );
    }

    for (final e in exams.where((e) => isSameDay(e.dateTime, day))) {
      final course = _courses[e.courseId];
      items.add(
        AgendaItem(
          kind: AgendaKind.exam,
          sourceId: e.id,
          title: '${course?.code ?? ''} ${e.type.label}'.trim(),
          subtitle: course?.name ?? '',
          start: e.dateTime,
          durationMinutes: e.durationMinutes,
          courseColor: course?.color,
          note: e.venue.isEmpty ? '' : e.venue,
          priority: Priority.high,
          hasReminder: true,
        ),
      );
    }

    for (final s in sessions.where(
      (s) => !s.isFocus && isSameDay(s.start, day),
    )) {
      final course = _courses[s.courseId];
      items.add(
        AgendaItem(
          kind: AgendaKind.study,
          sourceId: s.id,
          title: s.title,
          subtitle: course?.code ?? '',
          start: s.start,
          durationMinutes: s.plannedMinutes,
          done: s.completed,
          courseColor: course?.color,
          hasReminder: s.reminder,
        ),
      );
    }
    return items;
  }

  AgendaItem _taskItem(
    Task t,
    DateTime now, {
    required DateTime start,
    bool done = false,
    bool suggested = false,
  }) {
    final course = _courses[t.courseId];
    return AgendaItem(
      kind: t.kind == TaskKind.assignment
          ? AgendaKind.assignment
          : AgendaKind.task,
      sourceId: t.id,
      title: t.title,
      subtitle: course?.code ?? '',
      start: start,
      durationMinutes: t.estimatedMinutes,
      priority: t.priority,
      done: done,
      suggested: suggested,
      courseColor: course?.color,
      hasReminder: t.hasReminder,
      note: t.deadline == null || done ? '' : formatDue(t.deadline!, now),
    );
  }

  /// Free gaps on [day] between fixed items, inside the planning window.
  /// For today, gaps never start before "now" (rounded up to 15 minutes).
  List<_Gap> _freeGaps(DateTime day, List<AgendaItem> fixed, DateTime now) {
    var cursor = dayStartMinutes;
    if (isSameDay(day, now)) {
      final nowRounded = ((minutesOfDay(now) + 14) ~/ 15) * 15;
      cursor = math.max(cursor, nowRounded);
    }

    final busy =
        fixed
            .where((i) => i.start != null)
            .map(
              (i) => (
                minutesOfDay(i.start!),
                minutesOfDay(i.start!) + i.durationMinutes,
              ),
            )
            .toList()
          ..sort((a, b) => a.$1.compareTo(b.$1));

    final gaps = <_Gap>[];
    for (final (start, end) in busy) {
      if (start > cursor) {
        gaps.add(_Gap(day, cursor, math.min(start, dayEndMinutes)));
      }
      cursor = math.max(cursor, end);
      if (cursor >= dayEndMinutes) break;
    }
    if (cursor < dayEndMinutes) gaps.add(_Gap(day, cursor, dayEndMinutes));
    return gaps.where((g) => g.minutes > 0).toList();
  }
}

/// A mutable free interval used only while planning.
class _Gap {
  _Gap(this.day, this.startMin, this.endMin);
  final DateTime day;
  int startMin;
  final int endMin;

  int get minutes => math.max(0, endMin - startMin);
  DateTime get start => atMinutes(day, startMin);
  void consume(int m) => startMin += m;
}
