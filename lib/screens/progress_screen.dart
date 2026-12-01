import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../app/theme.dart';
import '../models/agenda_item.dart';
import '../utils/dates.dart';
import '../widgets/bar_chart.dart';
import '../widgets/progress_ring.dart';
import '../widgets/section_header.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final now = DateTime.now();
    final stats = store.weeklyStats(now);
    final today = store.planner.planToday(now);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final workloadTotal = stats.upcomingWorkload.fold<int>(
      0,
      (s, d) => s + d.value,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress'),
        actions: [
          IconButton(
            tooltip: 'Focus timer',
            icon: const Icon(Icons.timer_outlined),
            onPressed: () => Routes.focus(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  ProgressRing(value: today.completion, size: 76, stroke: 8),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Today', style: text.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          '${today.doneCount} of ${today.checkableCount} planned items done',
                          style: text.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader('Last 7 days'),
          Card(
            child: Column(
              children: [
                _StatRow(
                  Icons.task_alt_rounded,
                  'Tasks completed',
                  '${stats.tasksCompleted}',
                  colors.kind(AgendaKind.task),
                ),
                _StatRow(
                  Icons.auto_stories_rounded,
                  'Study time',
                  formatDuration(stats.studyMinutes),
                  colors.kind(AgendaKind.study),
                ),
                _StatRow(
                  Icons.school_rounded,
                  'Classes attended',
                  '${stats.classesAttended}',
                  colors.kind(AgendaKind.classSession),
                ),
                _StatRow(
                  Icons.assignment_rounded,
                  'Assignments completed',
                  '${stats.assignmentsCompleted}',
                  colors.kind(AgendaKind.assignment),
                ),
                _StatRow(
                  Icons.timer_rounded,
                  'Focus sessions',
                  '${stats.focusSessions}',
                  scheme.primary,
                ),
              ],
            ),
          ),
          const SectionHeader('Study hours'),
          _ChartCard(
            caption: 'Minutes studied per day',
            child: SimpleBarChart(
              values: stats.dailyStudyMinutes,
              color: colors.kind(AgendaKind.study),
              format: (m) =>
                  m >= 60 ? '${(m / 60).toStringAsFixed(1)}h' : '${m}m',
            ),
          ),
          const SectionHeader('Daily completion'),
          _ChartCard(
            caption: 'Tasks, classes and study sessions completed',
            child: SimpleBarChart(
              values: stats.dailyCompleted,
              color: scheme.primary,
            ),
          ),
          const SectionHeader('Upcoming workload'),
          _ChartCard(
            caption: workloadTotal == 0
                ? 'No deadlines in the next 7 days'
                : '${formatDuration(workloadTotal)} of work due in the next 7 days',
            child: SimpleBarChart(
              values: stats.upcomingWorkload,
              color: colors.kind(AgendaKind.assignment),
              format: (m) =>
                  m >= 60 ? '${(m / 60).toStringAsFixed(1)}h' : '${m}m',
            ),
          ),
          if (stats.recentlyCompleted.isNotEmpty) ...[
            const SectionHeader('Recently completed'),
            Card(
              child: Column(
                children: [
                  for (final t in stats.recentlyCompleted)
                    ListTile(
                      leading: Icon(
                        Icons.check_circle_rounded,
                        color: colors.success,
                      ),
                      title: Text(t.title),
                      subtitle: Text(
                        '${store.course(t.courseId)?.code ?? t.kind.label} · ${formatShortDate(t.completedAt!)}',
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.icon, this.label, this.value, this.color);
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(label),
        trailing: Text(value, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.caption, required this.child});
  final String caption;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                caption,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}
