import '../models/class_schedule.dart';
import '../models/enums.dart';
import '../models/study_session.dart';
import '../models/task.dart';
import '../utils/dates.dart';

/// One value per day for a 7-day chart.
class DayValue {
  const DayValue(this.day, this.value);
  final DateTime day;
  final int value;
}

class WeeklyStats {
  const WeeklyStats({
    required this.tasksCompleted,
    required this.assignmentsCompleted,
    required this.studyMinutes,
    required this.classesAttended,
    required this.focusSessions,
    required this.dailyCompleted,
    required this.dailyStudyMinutes,
    required this.upcomingWorkload,
    required this.recentlyCompleted,
  });

  final int tasksCompleted;
  final int assignmentsCompleted;
  final int studyMinutes;
  final int classesAttended;
  final int focusSessions;

  /// Tasks + classes + sessions completed per day, last 7 days.
  final List<DayValue> dailyCompleted;
  final List<DayValue> dailyStudyMinutes;

  /// Estimated minutes of unfinished work due on each of the next 7 days.
  final List<DayValue> upcomingWorkload;
  final List<Task> recentlyCompleted;
}

/// Computes Progress statistics for a rolling 7-day window ending today.
/// A rolling window is used instead of Monday–Sunday so the screen is
/// useful on Mondays too.
class StatsService {
  static WeeklyStats compute({
    required DateTime now,
    required List<Task> tasks,
    required List<ClassSchedule> classes,
    required List<StudySession> sessions,
  }) {
    final today = startOfDay(now);
    final days = [
      for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i)),
    ];
    final from = days.first;
    bool inWindow(DateTime d) => !d.isBefore(from) && !d.isAfter(now);

    final completedTasks =
        tasks
            .where(
              (t) =>
                  t.isCompleted &&
                  t.completedAt != null &&
                  inWindow(t.completedAt!),
            )
            .toList()
          ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));
    final doneSessions = sessions
        .where((s) => s.completed && inWindow(s.start))
        .toList();

    final dayKeys = {for (final d in days) dayKey(d)};
    var attended = 0;
    final attendedPerDay = <String, int>{};
    for (final c in classes) {
      for (final k in c.attendedDays.where(dayKeys.contains)) {
        attended++;
        attendedPerDay[k] = (attendedPerDay[k] ?? 0) + 1;
      }
    }

    final dailyCompleted = [
      for (final d in days)
        DayValue(
          d,
          completedTasks.where((t) => isSameDay(t.completedAt!, d)).length +
              doneSessions.where((s) => isSameDay(s.start, d)).length +
              (attendedPerDay[dayKey(d)] ?? 0),
        ),
    ];
    final dailyStudy = [
      for (final d in days)
        DayValue(
          d,
          doneSessions
              .where((s) => isSameDay(s.start, d))
              .fold(0, (sum, s) => sum + s.studiedMinutes),
        ),
    ];
    final workload = [
      for (var i = 0; i < 7; i++)
        () {
          final d = today.add(Duration(days: i));
          return DayValue(
            d,
            tasks
                .where(
                  (t) =>
                      !t.isCompleted &&
                      t.deadline != null &&
                      isSameDay(t.deadline!, d),
                )
                .fold(0, (sum, t) => sum + t.estimatedMinutes),
          );
        }(),
    ];

    return WeeklyStats(
      tasksCompleted: completedTasks.length,
      assignmentsCompleted: completedTasks
          .where((t) => t.kind == TaskKind.assignment)
          .length,
      studyMinutes: doneSessions.fold(0, (sum, s) => sum + s.studiedMinutes),
      classesAttended: attended,
      focusSessions: doneSessions.where((s) => s.isFocus).length,
      dailyCompleted: dailyCompleted,
      dailyStudyMinutes: dailyStudy,
      upcomingWorkload: workload,
      recentlyCompleted: completedTasks.take(5).toList(),
    );
  }
}
