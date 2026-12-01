import 'package:flutter_test/flutter_test.dart';
import 'package:studentflow/services/course_parser.dart';

void main() {
  test('reads a course list with lecturers and credits', () {
    final courses = parseCourses('''
Semester 1 Registration
ACS 114  Object-Oriented Programming  Dr. Joshua Okemwa  4
MAT-121 Differential Calculus 3
ICS112 | Programming | Mr. Peter Mwangi
ROOM 101
''');
    expect(courses.map((c) => c.code), ['ACS 114', 'MAT 121', 'ICS 112']);
    expect(courses[0].name, 'Object-Oriented Programming');
    expect(courses[0].lecturer, 'Dr. Joshua Okemwa');
    expect(courses[0].creditHours, 4);
    expect(courses[1].name, 'Differential Calculus');
    expect(courses[1].creditHours, 3);
    expect(courses[2].lecturer, 'Mr. Peter Mwangi');
  });

  test('timetable rows: strips days, times and rooms; dedups codes', () {
    final courses = parseCourses('''
Monday 08:00-10:00 MAT 121 Calculus A12
Thursday 10:00 - 12:00 MAT 121 Calculus A12
Wed 9.00-11.00 ENG 112 Communication Skills B4
''');
    expect(courses.length, 2);
    expect(courses[0].name, 'Calculus');
    expect(courses[1].code, 'ENG 112');
    expect(courses[1].name, 'Communication Skills');
  });

  test('name on the next line and OCR digit slips', () {
    final courses = parseCourses('ACS 1I4\nObject Oriented Programming\nENG 112');
    expect(courses[0].code, 'ACS 114');
    expect(courses[0].name, 'Object Oriented Programming');
    expect(courses[1].name, '');
  });

  test('icon guess', () {
    expect(guessCourseIcon('Differential Calculus'), 'math');
    expect(guessCourseIcon('Communication Skills'), 'chat');
  });
}
