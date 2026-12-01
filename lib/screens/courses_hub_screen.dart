import 'package:flutter/material.dart';

import 'courses_screen.dart';
import 'exams_screen.dart';
import 'schedflow_screen.dart';
import 'timetable_screen.dart';

/// Courses tab: everything academic in one place.
class CoursesHubScreen extends StatelessWidget {
  const CoursesHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Courses'),
          actions: [
            IconButton(
              icon: const Icon(Icons.terminal_rounded),
              tooltip: 'SchedFlow Language',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SchedFlowScreen(),
                ),
              ),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Courses'),
              Tab(text: 'Timetable'),
              Tab(text: 'Exams'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            CoursesScreen(embedded: true),
            TimetableScreen(embedded: true),
            ExamsScreen(embedded: true),
          ],
        ),
      ),
    );
  }
}
