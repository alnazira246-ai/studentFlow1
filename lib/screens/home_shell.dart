import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../services/focus_controller.dart';
import '../widgets/add_sheet.dart';
import 'calendar_screen.dart';
import 'courses_hub_screen.dart';
import 'progress_screen.dart';
import 'tasks_screen.dart';
import 'today_screen.dart';

/// Bottom navigation with the four main tabs and the central + button.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _pages = [
    TodayScreen(),
    CalendarScreen(),
    TasksScreen(),
    CoursesHubScreen(),
    ProgressScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      floatingActionButton: _index == 4
          ? null
          : FloatingActionButton(
              tooltip: 'Add',
              onPressed: () => showAddSheet(context),
              child: const Icon(Icons.add_rounded, size: 30),
            ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _FocusBanner(),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.wb_sunny_outlined),
                selectedIcon: Icon(Icons.wb_sunny_rounded),
                label: 'Today',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Calendar',
              ),
              NavigationDestination(
                icon: Icon(Icons.task_alt_outlined),
                selectedIcon: Icon(Icons.task_alt_rounded),
                label: 'Tasks',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book_rounded),
                label: 'Courses',
              ),
              NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights_rounded),
                label: 'Progress',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Slim bar shown while a focus session runs in the background.
class _FocusBanner extends StatelessWidget {
  const _FocusBanner();

  @override
  Widget build(BuildContext context) {
    final focus = FocusTimerScope.of(context);
    if (!focus.isActive) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final r = focus.remaining;
    final time =
        '${r.inMinutes.toString().padLeft(2, '0')}:${(r.inSeconds % 60).toString().padLeft(2, '0')}';
    final rest = focus.phase == FocusPhase.rest;
    return Material(
      color: rest ? scheme.tertiaryContainer : scheme.primaryContainer,
      child: InkWell(
        onTap: () => Routes.focus(context),
        child: SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(
                  rest ? Icons.coffee_rounded : Icons.timer_rounded,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    rest ? 'Break time' : focus.title,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Text(time, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(width: 4),
                Icon(
                  focus.running
                      ? Icons.chevron_right_rounded
                      : Icons.pause_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
