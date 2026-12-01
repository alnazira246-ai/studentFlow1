import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studentflow/app/app.dart';
import 'package:studentflow/services/app_store.dart';

import 'helpers/test_store.dart';

/// Drives the real screens: navigation, forms, validation and results.
void main() {
  late AppStore store;

  Future<void> launch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    store = AppStore(store: MemoryLocalStore(), notifications: FakeNotifications());
    await store.init();
    await tester.pumpWidget(StudentFlowApp(store: store));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tab(WidgetTester tester, String name) async {
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
    await settle(tester);
  }

  Future<void> openAdd(WidgetTester tester, String option) async {
    await tester.tap(find.byType(FloatingActionButton));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp('^Add $option\\.')));
    await settle(tester);
  }

  testWidgets('every tab and Courses sub-tab renders', (tester) async {
    await launch(tester);
    expect(find.textContaining('Adam'), findsOneWidget);
    expect(find.text('CLASSES TODAY').evaluate().isNotEmpty ||
        find.text("TODAY'S PLAN").evaluate().isNotEmpty, isTrue);
    for (final t in ['Calendar', 'Tasks', 'Courses', 'Progress', 'Today']) {
      await tab(tester, t);
      expect(tester.takeException(), isNull, reason: t);
    }
    await tab(tester, 'Courses');
    for (final sub in ['Timetable', 'Exams', 'Courses']) {
      await tester.tap(find.widgetWithText(Tab, sub));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: sub);
    }
    expect(find.text('MAT 121'), findsWidgets);
  });

  testWidgets('add a task: validation, save, shows in Tasks, complete it', (tester) async {
    await launch(tester);
    await openAdd(tester, 'Task');
    expect(find.text('New task'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Please enter a title'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Title'), 'Read chapter 5');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(store.tasks.any((t) => t.title == 'Read chapter 5'), isTrue);

    await tab(tester, 'Tasks');
    expect(find.text('Read chapter 5'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Complete Read chapter 5'));
    await settle(tester);
    expect(store.tasks.firstWhere((t) => t.title == 'Read chapter 5').isCompleted, isTrue);
  });

  testWidgets('add a course with two class times; they reach the timetable', (tester) async {
    await launch(tester);
    await openAdd(tester, 'Course');
    expect(find.text('New course'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Course code'), 'phy 101');
    await tester.enterText(find.widgetWithText(TextFormField, 'Course name'), 'Physics');
    await tester.ensureVisible(find.text('Add class time'));
    await tester.tap(find.text('Add class time'));
    await settle(tester);
    await tester.ensureVisible(find.text('Add another time'));
    await tester.tap(find.text('Add another time'));
    await settle(tester);
    await tester.tap(find.text('Save'));
    await settle(tester);

    final phy = store.courses.firstWhere((c) => c.code == 'PHY 101');
    final classes = store.classes.where((c) => c.courseId == phy.id).toList();
    expect(classes.length, 2);
    expect(classes.map((c) => c.weekday).toSet(), {1, 2});
    expect(classes.every((c) => c.endMinutes > c.startMinutes), isTrue);
  });

  testWidgets('new class form can create a course inline', (tester) async {
    await launch(tester);
    await openAdd(tester, 'Class');
    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await settle(tester);
    await tester.tap(find.text('Add new course').last);
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Course code'), 'BIO 110');
    await tester.enterText(find.widgetWithText(TextFormField, 'Course name'), 'Biology');
    await tester.tap(find.text('Save'));
    await settle(tester);
    // Back on New class with the course selected.
    expect(find.text('New class'), findsOneWidget);
    expect(find.textContaining('BIO 110'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await settle(tester);
    final bio = store.courses.firstWhere((c) => c.code == 'BIO 110');
    expect(store.classes.where((c) => c.courseId == bio.id).length, 1);
  });

  testWidgets('scan courses from pasted text skips existing ones', (tester) async {
    await launch(tester);
    await tab(tester, 'Courses');
    await tester.tap(find.text('Scan photo'));
    await settle(tester);
    await tester.tap(find.text('Paste text instead'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last,
        'MAT 121 Differential Calculus\nCHE 101 General Chemistry Dr. Ali Hassan 3');
    await tester.tap(find.text('Find courses'));
    await settle(tester);
    expect(find.text('Already in your courses'), findsOneWidget);
    expect(find.text('Add 1 course'), findsOneWidget);
    await tester.tap(find.text('Add 1 course'));
    await settle(tester);
    final che = store.courses.firstWhere((c) => c.code == 'CHE 101');
    expect(che.name, 'General Chemistry');
    expect(che.lecturer, 'Dr. Ali Hassan');
    expect(store.courses.where((c) => c.code == 'MAT 121').length, 1);
  });

  testWidgets('add exam and study session', (tester) async {
    await launch(tester);
    await openAdd(tester, 'Exam');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('Choose a course'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await settle(tester);
    await tester.tap(find.textContaining('ICS 112').last);
    await settle(tester);
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(store.exams.length, 5);

    await openAdd(tester, 'Study Session');
    await tester.enterText(find.byType(TextFormField).first, 'Revise loops');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(store.sessions.any((s) => s.title == 'Revise loops'), isTrue);
  });

  testWidgets('focus timer runs and shows in the bottom banner', (tester) async {
    await launch(tester);
    await tester.tap(find.byTooltip('Start focus session'));
    await settle(tester);
    await tester.tap(find.text('Start 25-minute focus'));
    await settle(tester);
    expect(find.text('FOCUS SESSION'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await settle(tester);
    expect(find.text('Resume'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.text('Focus session'), findsOneWidget); // banner
    // Stop it so no timer is left running.
    await tester.tap(find.text('Focus session'));
    await settle(tester);
    await tester.tap(find.text('Stop'));
    await settle(tester);
  });

  testWidgets('settings: dark mode and profile', (tester) async {
    await launch(tester);
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.tap(find.text('Dark'));
    await settle(tester);
    expect(store.themeMode, ThemeMode.dark);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await settle(tester);
    for (final t in ['Calendar', 'Tasks', 'Courses', 'Progress', 'Today']) {
      await tab(tester, t);
      expect(tester.takeException(), isNull, reason: 'dark $t');
    }
  });
}
