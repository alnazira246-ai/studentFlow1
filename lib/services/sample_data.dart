import 'package:uuid/uuid.dart';

import '../models/class_schedule.dart';
import '../models/course.dart';
import '../models/enums.dart';
import '../models/exam.dart';
import '../models/student.dart';
import '../models/study_session.dart';
import '../models/task.dart';
import '../repositories/app_repository.dart';
import '../utils/dates.dart';

/// Realistic demo data so the app looks complete on first launch.
/// All dates are relative to [now], so the demo never goes stale.
class SampleData {
  static const student = Student(
    name: 'Adam',
    program: 'BSc Applied Computer Science',
    semester: 'Semester 1',
  );

  static Future<void> seed(AppRepository repo, DateTime now) async {
    const uuid = Uuid();
    final today = startOfDay(now);
    DateTime day(int offset, [int h = 0, int m = 0]) =>
        today.add(Duration(days: offset, hours: h, minutes: m));

    final mat = Course(
      id: uuid.v4(),
      code: 'MAT 121',
      name: 'Differential Calculus',
      lecturer: 'Dr. Grace Wanjiru',
      room: 'A12',
      colorValue: courseColors[0],
      iconKey: 'math',
      creditHours: 3,
    );
    final acs = Course(
      id: uuid.v4(),
      code: 'ACS 114',
      name: 'Object-Oriented Programming',
      lecturer: 'Dr. Joshua Okemwa',
      room: 'LAB 2',
      colorValue: courseColors[1],
      iconKey: 'code',
      creditHours: 4,
    );
    final ics = Course(
      id: uuid.v4(),
      code: 'ICS 112',
      name: 'Programming',
      lecturer: 'Mr. Peter Mwangi',
      room: 'LAB 1',
      colorValue: courseColors[2],
      iconKey: 'code',
      creditHours: 3,
    );
    final eng = Course(
      id: uuid.v4(),
      code: 'ENG 112',
      name: 'Communication Skills',
      lecturer: 'Ms. Ruth Achieng',
      room: 'B4',
      colorValue: courseColors[3],
      iconKey: 'chat',
      creditHours: 2,
    );
    for (final c in [mat, acs, ics, eng]) {
      await repo.courses.save(c);
    }

    // Weekly timetable: (course, weekday, start, end)
    final timetable = [
      (mat, DateTime.monday, 8 * 60, 10 * 60),
      (mat, DateTime.thursday, 10 * 60, 12 * 60),
      (acs, DateTime.tuesday, 8 * 60, 10 * 60),
      (acs, DateTime.friday, 11 * 60, 13 * 60),
      (ics, DateTime.tuesday, 14 * 60, 16 * 60),
      (ics, DateTime.thursday, 14 * 60, 15 * 60),
      (eng, DateTime.wednesday, 9 * 60, 11 * 60),
      (eng, DateTime.friday, 8 * 60, 9 * 60 + 30),
    ];
    for (final (course, weekday, start, end) in timetable) {
      // Mark classes from the last 6 days as attended so Progress has data.
      final attended = <String>{};
      for (var i = 1; i <= 6; i++) {
        final d = today.subtract(Duration(days: i));
        if (d.weekday == weekday) attended.add(dayKey(d));
      }
      await repo.classes.save(
        ClassSchedule(
          id: uuid.v4(),
          courseId: course.id,
          weekday: weekday,
          startMinutes: start,
          endMinutes: end,
          room: course.room,
          attendedDays: attended,
        ),
      );
    }

    final tasks = [
      Task(
        id: uuid.v4(),
        title: 'Python Assignment',
        description: 'Loops and functions exercises 1–8.',
        courseId: ics.id,
        kind: TaskKind.assignment,
        deadline: day(1, 23, 59),
        priority: Priority.high,
        estimatedMinutes: 60,
        reminderMinutesBefore: 24 * 60,
        createdAt: day(-3),
      ),
      Task(
        id: uuid.v4(),
        title: 'MAT 121 problem set 2',
        courseId: mat.id,
        kind: TaskKind.assignment,
        deadline: day(2, 17),
        priority: Priority.medium,
        estimatedMinutes: 45,
        createdAt: day(-2),
      ),
      Task(
        id: uuid.v4(),
        title: 'ENG reading: Chapter 3',
        courseId: eng.id,
        deadline: day(4, 9),
        priority: Priority.low,
        estimatedMinutes: 30,
        createdAt: day(-1),
      ),
      Task(
        id: uuid.v4(),
        title: 'OOP lab report',
        description: 'Classes and inheritance lab write-up.',
        courseId: acs.id,
        kind: TaskKind.assignment,
        deadline: day(6, 12),
        priority: Priority.high,
        estimatedMinutes: 90,
        status: TaskStatus.inProgress,
        reminderMinutesBefore: 24 * 60,
        createdAt: day(-4),
      ),
      Task(
        id: uuid.v4(),
        title: 'Essay outline',
        courseId: eng.id,
        kind: TaskKind.assignment,
        deadline: day(-1, 18),
        priority: Priority.medium,
        estimatedMinutes: 20,
        createdAt: day(-5),
      ),
      Task(
        id: uuid.v4(),
        title: 'Review OOP lecture notes',
        courseId: acs.id,
        deadline: day(0, 21),
        priority: Priority.low,
        estimatedMinutes: 30,
        createdAt: day(-1),
      ),
      // Completed history for the Progress screen.
      Task(
        id: uuid.v4(),
        title: 'MAT 121 tutorial 1',
        courseId: mat.id,
        kind: TaskKind.assignment,
        deadline: day(-2, 17),
        priority: Priority.medium,
        estimatedMinutes: 40,
        status: TaskStatus.completed,
        createdAt: day(-6),
        completedAt: day(-2, 16),
      ),
      Task(
        id: uuid.v4(),
        title: 'Install Java JDK and IDE',
        courseId: acs.id,
        priority: Priority.medium,
        estimatedMinutes: 30,
        status: TaskStatus.completed,
        createdAt: day(-6),
        completedAt: day(-4, 19),
      ),
      Task(
        id: uuid.v4(),
        title: 'ICS 112 lab exercise 1',
        courseId: ics.id,
        kind: TaskKind.assignment,
        deadline: day(-3, 23),
        priority: Priority.high,
        estimatedMinutes: 60,
        status: TaskStatus.completed,
        createdAt: day(-6),
        completedAt: day(-3, 20),
      ),
      Task(
        id: uuid.v4(),
        title: 'ENG 112 vocabulary list',
        courseId: eng.id,
        priority: Priority.low,
        estimatedMinutes: 15,
        status: TaskStatus.completed,
        createdAt: day(-5),
        completedAt: day(-1, 11),
      ),
    ];
    for (final t in tasks) {
      await repo.tasks.save(t);
    }

    final exams = [
      Exam(
        id: uuid.v4(),
        courseId: ics.id,
        type: ExamType.quiz,
        dateTime: day(3, 14),
        durationMinutes: 45,
        venue: 'LAB 1',
        notes: 'Loops, lists and functions.',
      ),
      Exam(
        id: uuid.v4(),
        courseId: mat.id,
        type: ExamType.cat,
        dateTime: day(9, 9),
        durationMinutes: 90,
        venue: 'Room A12',
        notes: 'Limits and derivatives.',
      ),
      Exam(
        id: uuid.v4(),
        courseId: acs.id,
        type: ExamType.midterm,
        dateTime: day(16, 10),
        durationMinutes: 120,
        venue: 'Main Hall',
      ),
      Exam(
        id: uuid.v4(),
        courseId: eng.id,
        type: ExamType.finalExam,
        dateTime: day(40, 8),
        durationMinutes: 120,
        venue: 'Main Hall',
      ),
    ];
    for (final e in exams) {
      await repo.exams.save(e);
    }

    final sessions = [
      StudySession(
        id: uuid.v4(),
        title: 'MAT 121 revision',
        courseId: mat.id,
        start: day(0, 10, 30),
        plannedMinutes: 45,
      ),
      StudySession(
        id: uuid.v4(),
        title: 'ICS quiz prep',
        courseId: ics.id,
        start: day(2, 16, 30),
        plannedMinutes: 50,
      ),
      // Past focus sessions (history).
      for (final (offset, minutes, course) in [
        (-6, 25, mat),
        (-5, 50, ics),
        (-5, 25, ics),
        (-4, 50, acs),
        (-3, 25, eng),
        (-3, 50, ics),
        (-2, 75, mat),
        (-1, 50, acs),
        (-1, 25, eng),
      ])
        StudySession(
          id: uuid.v4(),
          title: '${course.code} focus',
          courseId: course.id,
          start: day(offset, 15),
          plannedMinutes: minutes,
          actualMinutes: minutes,
          completed: true,
          isFocus: true,
          reminder: false,
        ),
    ];
    for (final s in sessions) {
      await repo.sessions.save(s);
    }
  }
}
