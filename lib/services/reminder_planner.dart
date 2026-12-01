import '../models/class_schedule.dart';
import '../models/course.dart';
import '../models/exam.dart';
import '../models/study_session.dart';
import '../models/task.dart';
import '../utils/dates.dart';

/// Reminder categories. Each one gets its own Android notification channel
/// so the student can mute, for example, class reminders only.
enum ReminderType {
  classReminder('Class reminders'),
  deadline('Assignment deadlines'),
  exam('Exam reminders'),
  study('Study session reminders');

  const ReminderType(this.label);
  final String label;
}

class Reminder {
  const Reminder({
    required this.type,
    required this.at,
    required this.title,
    required this.body,
  });
  final ReminderType type;
  final DateTime at;
  final String title;
  final String body;
}

/// Builds the list of reminders for the next [horizonDays] days.
///
/// Notifications are rebuilt from scratch whenever data changes: simpler and
/// more reliable than tracking individual notification ids. iOS allows 64
/// pending notifications, so the list is capped at [maxReminders].
class ReminderPlanner {
  static const horizonDays = 7;
  static const maxReminders = 60;
  static const classLeadMinutes = 15;
  static const studyLeadMinutes = 10;

  static List<Reminder> build({
    required DateTime now,
    required List<Course> courses,
    required List<Task> tasks,
    required List<ClassSchedule> classes,
    required List<Exam> exams,
    required List<StudySession> sessions,
  }) {
    final byId = {for (final c in courses) c.id: c};
    final end = now.add(const Duration(days: horizonDays));
    final out = <Reminder>[];
    void add(Reminder r) {
      if (r.at.isAfter(now) && r.at.isBefore(end)) out.add(r);
    }

    for (var i = 0; i <= horizonDays; i++) {
      final day = startOfDay(now).add(Duration(days: i));
      for (final c in classes.where((c) => c.weekday == day.weekday)) {
        final course = byId[c.courseId];
        final start = atMinutes(day, c.startMinutes);
        add(
          Reminder(
            type: ReminderType.classReminder,
            at: start.subtract(const Duration(minutes: classLeadMinutes)),
            title: '${course?.code ?? 'Class'} at ${formatTime(start)}',
            body: [
              course?.name,
              if (c.room.isNotEmpty) 'Room ${c.room}',
            ].whereType<String>().join(' · '),
          ),
        );
      }
    }

    for (final t in tasks.where((t) => !t.isCompleted && t.hasReminder)) {
      add(
        Reminder(
          type: ReminderType.deadline,
          at: t.deadline!.subtract(Duration(minutes: t.reminderMinutesBefore!)),
          title: t.title,
          body: formatDue(t.deadline!, now),
        ),
      );
    }

    for (final e in exams) {
      final name = '${byId[e.courseId]?.code ?? ''} ${e.type.label}'.trim();
      add(
        Reminder(
          type: ReminderType.exam,
          at: e.dateTime.subtract(const Duration(days: 1)),
          title: '$name tomorrow',
          body:
              '${formatTime(e.dateTime)}${e.venue.isEmpty ? '' : ' · ${e.venue}'}',
        ),
      );
      add(
        Reminder(
          type: ReminderType.exam,
          at: e.dateTime.subtract(const Duration(hours: 1)),
          title: '$name in 1 hour',
          body: e.venue.isEmpty ? 'Good luck!' : '${e.venue} · Good luck!',
        ),
      );
    }

    for (final s in sessions.where(
      (s) => s.reminder && !s.completed && !s.isFocus,
    )) {
      add(
        Reminder(
          type: ReminderType.study,
          at: s.start.subtract(const Duration(minutes: studyLeadMinutes)),
          title: '${s.title} at ${formatTime(s.start)}',
          body: formatDuration(s.plannedMinutes),
        ),
      );
    }

    out.sort((a, b) => a.at.compareTo(b.at));
    return out.take(maxReminders).toList();
  }
}
