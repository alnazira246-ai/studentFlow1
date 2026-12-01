import 'dart:async';

import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../models/agenda_item.dart';
import '../services/planner.dart';
import '../utils/dates.dart';
import '../widgets/add_sheet.dart';
import '../widgets/agenda_card.dart';
import '../widgets/class_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/exam_countdown_card.dart';
import '../widgets/priority_tile.dart';
import '../widgets/progress_ring.dart';
import '../widgets/section_header.dart';

/// The heart of the app. Answers, in order:
///   1. What do I have today?   → Today's plan
///   2. What should I do first? → Your priorities
///   3. How much time do I have? → free-time chip in the header
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    // Refresh once a minute so "now", free time and suggestions stay current.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final now = DateTime.now();
    final planner = store.planner;
    final plan = planner.planToday(now);
    final exams = planner
        .upcomingExams(now)
        .where((e) => daysBetween(now, e.dateTime) <= 14)
        .take(1)
        .toList();
    final classes = plan.items
        .where((i) => i.kind == AgendaKind.classSession)
        .toList();
    final others = plan.items
        .where((i) => i.kind != AgendaKind.classSession)
        .toList();
    final topPriorities = plan.priorities.take(3).toList();

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverToBoxAdapter(
              child: _Header(
                name: store.student.name,
                now: now,
                plan: plan,
                onSettings: () => Routes.settings(context),
                onFocus: () => Routes.focus(context),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.list(
              children: [
                if (plan.items.isEmpty) ...[
                  const SectionHeader("Today's plan"),
                  EmptyState(
                    icon: Icons.wb_sunny_rounded,
                    title: 'Your day is clear',
                    message:
                        'Add a class, task or study session to start planning.',
                    actionLabel: 'Add something',
                    onAction: () => showAddSheet(context),
                    compact: true,
                  ),
                ],
                if (classes.isNotEmpty) ...[
                  SectionHeader(
                    'Classes today',
                    actionLabel: 'Timetable',
                    onAction: () => Routes.timetable(context),
                  ),
                  // Cards size to their content; several classes scroll sideways.
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, c) in classes.indexed) ...[
                            if (i > 0) const SizedBox(width: 10),
                            ClassCard(
                              item: c,
                              width: classes.length == 1
                                  ? MediaQuery.sizeOf(context).width - 32
                                  : 240,
                              onTap: () => Routes.openAgendaItem(context, c),
                              onToggle: () => store.toggleAgendaItem(c, now),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
                if (others.isNotEmpty) ...[
                  const SectionHeader("Today's plan"),
                  for (final item in others)
                    AgendaCard(
                      key: ValueKey('${item.kind.name}-${item.sourceId}'),
                      item: item,
                      onTap: () => Routes.openAgendaItem(context, item),
                      onToggle: () => store.toggleAgendaItem(item, now),
                    ),
                ],
                if (topPriorities.isNotEmpty) ...[
                  SectionHeader(
                    'Your priorities',
                    actionLabel: plan.priorities.length > 3 ? 'See all' : null,
                    onAction: () => _showAllPriorities(context, plan, now),
                  ),
                  Card(
                    child: Column(
                      children: [
                        for (final st in topPriorities)
                          PriorityTile(
                            scored: st,
                            now: now,
                            course: store.course(st.task.courseId),
                            onTap: () =>
                                Routes.taskForm(context, task: st.task),
                          ),
                      ],
                    ),
                  ),
                ],
                if (exams.isNotEmpty) ...[
                  SectionHeader(
                    'Next exam',
                    actionLabel: 'All exams',
                    onAction: () => Routes.exams(context),
                  ),
                  for (final e in exams)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ExamCountdownCard(
                        exam: e,
                        course: store.course(e.courseId),
                        compact: true,
                        onTap: () => Routes.examForm(context, exam: e),
                      ),
                    ),
                ],
                const SizedBox(height: 96),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAllPriorities(BuildContext context, DayPlan plan, DateTime now) {
    final store = AppScope.read(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'All priorities',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final st in plan.priorities)
              PriorityTile(
                scored: st,
                now: now,
                course: store.course(st.task.courseId),
                onTap: () {
                  Navigator.pop(sheet);
                  Routes.taskForm(context, task: st.task);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.now,
    required this.plan,
    required this.onSettings,
    required this.onFocus,
  });

  final String name;
  final DateTime now;
  final DayPlan plan;
  final VoidCallback onSettings;
  final VoidCallback onFocus;

  String _message() {
    final n = plan.checkableCount;
    final left = n - plan.doneCount;
    if (n == 0) return 'Nothing planned yet. A good day to get ahead.';
    if (left == 0) return 'Everything done. Great work today!';
    if (plan.doneCount == 0) {
      return 'You have $n ${n == 1 ? 'thing' : 'things'} planned today.';
    }
    return '$left of $n left. Keep going!';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${greetingFor(now)}, $name 👋',
                style: text.headlineSmall,
              ),
            ),
            IconButton(
              tooltip: 'Settings',
              onPressed: onSettings,
              icon: CircleAvatar(
                radius: 18,
                backgroundColor: scheme.primaryContainer,
                child: Text(
                  name.isEmpty ? '?' : name[0].toUpperCase(),
                  style: text.titleMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ],
        ),
        Text(
          formatLongDate(now),
          style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Card(
          color: scheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ProgressRing(
                  value: plan.completion,
                  size: 68,
                  color: scheme.primary,
                  trackColor: scheme.surface.withValues(alpha: 0.6),
                  labelStyle: text.titleMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _message(),
                        style: text.titleSmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.hourglass_bottom_rounded,
                            size: 16,
                            color: scheme.onPrimaryContainer,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              plan.freeMinutes == 0
                                  ? 'No free time left today'
                                  : '${formatDuration(plan.freeMinutes)} free today',
                              style: text.bodyMedium?.copyWith(
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Start focus session',
                  onPressed: onFocus,
                  icon: const Icon(Icons.timer_outlined),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
