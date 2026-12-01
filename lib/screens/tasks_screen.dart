import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../models/task.dart';
import '../services/planner.dart';
import '../utils/dates.dart';
import '../widgets/empty_state.dart';
import '../widgets/task_tile.dart';

enum TaskFilter {
  active('Active'),
  today('Today'),
  upcoming('Upcoming'),
  overdue('Overdue'),
  completed('Completed');

  const TaskFilter(this.label);
  final String label;
}

enum TaskSort {
  smart('Smart priority'),
  deadline('Deadline'),
  priority('Priority'),
  duration('Shortest first'),
  title('Title');

  const TaskSort(this.label);
  final String label;
}

/// Filtering and sorting is pure logic, kept outside the widget.
List<Task> filterAndSortTasks({
  required List<Task> tasks,
  required TaskFilter filter,
  required TaskSort sort,
  required DateTime now,
  required Planner planner,
  String? courseId,
}) {
  final today = startOfDay(now);
  final tomorrow = today.add(const Duration(days: 1));
  bool matches(Task t) {
    if (courseId != null && t.courseId != courseId) return false;
    final d = t.deadline;
    return switch (filter) {
      TaskFilter.active => !t.isCompleted,
      TaskFilter.today =>
        !t.isCompleted && d != null && !d.isBefore(now) && d.isBefore(tomorrow),
      TaskFilter.upcoming =>
        !t.isCompleted && d != null && !d.isBefore(tomorrow),
      TaskFilter.overdue => t.isOverdue(now),
      TaskFilter.completed => t.isCompleted,
    };
  }

  final list = tasks.where(matches).toList();
  final far = DateTime(9999);
  switch (sort) {
    case TaskSort.smart:
      final order = {
        for (final (i, st) in planner.priorities(now).indexed) st.task.id: i,
      };
      list.sort(
        (a, b) => (order[a.id] ?? 1 << 30).compareTo(order[b.id] ?? 1 << 30),
      );
    case TaskSort.deadline:
      list.sort((a, b) => (a.deadline ?? far).compareTo(b.deadline ?? far));
    case TaskSort.priority:
      list.sort((a, b) => b.priority.weight.compareTo(a.priority.weight));
    case TaskSort.duration:
      list.sort((a, b) => a.estimatedMinutes.compareTo(b.estimatedMinutes));
    case TaskSort.title:
      list.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
  }
  if (filter == TaskFilter.completed) {
    list.sort(
      (a, b) => (b.completedAt ?? DateTime(0)).compareTo(
        a.completedAt ?? DateTime(0),
      ),
    );
  }
  return list;
}

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  TaskFilter _filter = TaskFilter.active;
  TaskSort _sort = TaskSort.smart;
  String? _courseId;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final now = DateTime.now();
    final courses = store.courses;
    final tasks = filterAndSortTasks(
      tasks: store.tasks,
      filter: _filter,
      sort: _sort,
      now: now,
      planner: store.planner,
      courseId: _courseId,
    );
    final overdueCount = store.tasks.where((t) => t.isOverdue(now)).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks'),
        actions: [
          PopupMenuButton<TaskSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => [
              for (final s in TaskSort.values)
                CheckedPopupMenuItem(
                  value: s,
                  checked: s == _sort,
                  child: Text(s.label),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final f in TaskFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(
                        f == TaskFilter.overdue && overdueCount > 0
                            ? '${f.label} ($overdueCount)'
                            : f.label,
                      ),
                      selected: _filter == f,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All courses'),
                    selected: _courseId == null,
                    onSelected: (_) => setState(() => _courseId = null),
                  ),
                ),
                for (final c in courses)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: CircleAvatar(backgroundColor: c.color, radius: 5),
                      label: Text(c.code),
                      selected: _courseId == c.id,
                      onSelected: (_) => setState(
                        () => _courseId = _courseId == c.id ? null : c.id,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: tasks.isEmpty
                ? ListView(children: [_empty(context)])
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final t = tasks[i];
                      return Dismissible(
                        key: ValueKey(t.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(
                            Icons.delete_outline_rounded,
                            color: Theme.of(
                              context,
                            ).colorScheme.onErrorContainer,
                          ),
                        ),
                        onDismissed: (_) => _delete(context, t),
                        child: TaskTile(
                          task: t,
                          now: now,
                          course: store.course(t.courseId),
                          onTap: () => Routes.taskForm(context, task: t),
                          onToggle: () =>
                              store.setTaskCompleted(t, !t.isCompleted),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) => switch (_filter) {
    TaskFilter.completed => const EmptyState(
      icon: Icons.emoji_events_outlined,
      title: 'No completed tasks yet',
      message: 'Finished work will show up here.',
    ),
    TaskFilter.overdue => const EmptyState(
      icon: Icons.verified_rounded,
      title: 'Nothing overdue',
      message: 'You are on top of your deadlines.',
    ),
    _ => EmptyState(
      icon: Icons.task_alt_rounded,
      title: 'No tasks here',
      message: 'Add assignments and study tasks to see them here.',
      actionLabel: 'Add task',
      onAction: () => Routes.taskForm(context),
    ),
  };

  void _delete(BuildContext context, Task t) {
    final store = AppScope.read(context);
    store.deleteTask(t.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Deleted "${t.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => store.saveTask(t),
          ),
        ),
      );
  }
}
