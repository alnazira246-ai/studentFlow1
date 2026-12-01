import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../utils/dates.dart';
import '../widgets/empty_state.dart';
import '../widgets/exam_countdown_card.dart';
import '../widgets/section_header.dart';

class ExamsScreen extends StatelessWidget {
  const ExamsScreen({super.key, this.embedded = false});

  /// True inside the Courses tab: no app bar or own add button.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final now = DateTime.now();
    final upcoming = store.exams.where((e) => e.dateTime.isAfter(now)).toList();
    final past = store.exams
        .where((e) => !e.dateTime.isAfter(now))
        .toList()
        .reversed
        .toList();

    final Widget body = store.exams.isEmpty
        ? EmptyState(
            icon: Icons.workspace_premium_rounded,
            title: 'No exams yet',
            message: 'Add CATs, quizzes and exams to see a countdown.',
            actionLabel: 'Add exam',
            onAction: () => Routes.examForm(context),
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              if (upcoming.isNotEmpty) ...[
                // The next exam gets the large countdown.
                ExamCountdownCard(
                  exam: upcoming.first,
                  course: store.course(upcoming.first.courseId),
                  onTap: () => Routes.examForm(context, exam: upcoming.first),
                ),
                if (upcoming.length > 1) const SectionHeader('Later'),
                for (final e in upcoming.skip(1))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: ListTile(
                        onTap: () => Routes.examForm(context, exam: e),
                        leading: CircleAvatar(
                          backgroundColor:
                              (store.course(e.courseId)?.color ?? Colors.grey)
                                  .withValues(alpha: 0.16),
                          child: Icon(
                            Icons.workspace_premium_rounded,
                            color: store.course(e.courseId)?.color,
                          ),
                        ),
                        title: Text(
                          '${store.course(e.courseId)?.code ?? ''} ${e.type.label}',
                        ),
                        subtitle: Text(
                          '${formatShortDate(e.dateTime)} · ${formatTime(e.dateTime)}${e.venue.isEmpty ? '' : ' · ${e.venue}'}',
                        ),
                        trailing: Text(
                          examCountdownText(e, now),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                    ),
                  ),
              ],
              if (past.isNotEmpty) ...[
                const SectionHeader('Past'),
                for (final e in past)
                  ListTile(
                    onTap: () => Routes.examForm(context, exam: e),
                    leading: const Icon(Icons.history_rounded),
                    title: Text(
                      '${store.course(e.courseId)?.code ?? ''} ${e.type.label}',
                    ),
                    subtitle: Text(formatShortDate(e.dateTime)),
                  ),
              ],
            ],
          );
    if (embedded) return body;
    return Scaffold(
      appBar: AppBar(title: const Text('Exams and CATs')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Routes.examForm(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Exam'),
      ),
      body: body,
    );
  }
}
