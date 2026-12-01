import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../widgets/empty_state.dart';

class CoursesScreen extends StatelessWidget {
  const CoursesScreen({super.key, this.embedded = false});

  /// True inside the Courses tab: no app bar or own add button.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final courses = store.courses;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final credits = courses.fold<int>(0, (s, c) => s + c.creditHours);

    final Widget body = courses.isEmpty
        ? ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              EmptyState(
                icon: Icons.menu_book_rounded,
                title: 'No courses yet',
                message:
                    'Add the courses you take this semester, or scan your course list.',
                actionLabel: 'Add course',
                onAction: () => Routes.courseForm(context),
              ),
              Center(
                child: OutlinedButton.icon(
                  onPressed: () => Routes.scanCourses(context),
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: const Text('Scan from photo'),
                ),
              ),
            ],
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => Routes.courseForm(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add course'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Routes.scanCourses(context),
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Scan photo'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 12),
                child: Text(
                  '${courses.length} courses · $credits credit hours',
                  style: text.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final c in courses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      onTap: () => Routes.courseDetail(context, c),
                      leading: CircleAvatar(
                        backgroundColor: c.color.withValues(alpha: 0.16),
                        child: Icon(c.icon, color: c.color),
                      ),
                      title: Text(c.code, style: text.titleMedium),
                      subtitle: Text(
                        [
                          c.name,
                          if (c.lecturer.isNotEmpty) c.lecturer,
                        ].join('\n'),
                      ),
                      isThreeLine: c.lecturer.isNotEmpty,
                    ),
                  ),
                ),
            ],
          );
    if (embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Courses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Routes.courseForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Course'),
      ),
      body: body,
    );
  }
}
