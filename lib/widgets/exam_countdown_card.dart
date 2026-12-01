import 'dart:async';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/agenda_item.dart';
import '../models/course.dart';
import '../models/exam.dart';
import '../utils/dates.dart';

/// Exam card with a live DAYS / HOURS / MINUTES countdown.
class ExamCountdownCard extends StatefulWidget {
  const ExamCountdownCard({
    super.key,
    required this.exam,
    this.course,
    this.onTap,
    this.compact = false,
  });

  final Exam exam;
  final Course? course;
  final VoidCallback? onTap;
  final bool compact;

  @override
  State<ExamCountdownCard> createState() => _ExamCountdownCardState();
}

class _ExamCountdownCardState extends State<ExamCountdownCard> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final examColor = AppColors.of(context).kind(AgendaKind.exam);
    final e = widget.exam;
    final left = e.dateTime.difference(DateTime.now());
    final past = left.isNegative;
    final name = '${widget.course?.code ?? ''} ${e.type.label}'
        .trim()
        .toUpperCase();

    return Card(
      child: InkWell(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.workspace_premium_rounded,
                    color: examColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      name,
                      style: text.titleSmall?.copyWith(
                        color: examColor,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                [
                  formatShortDate(e.dateTime),
                  formatTime(e.dateTime),
                  if (e.venue.isNotEmpty) e.venue,
                ].join(' · '),
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              if (past)
                Text('Finished', style: text.titleMedium)
              else
                Semantics(
                  label:
                      '${left.inDays} days, ${left.inHours % 24} hours, ${left.inMinutes % 60} minutes left',
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      _Unit(left.inDays, 'DAYS', widget.compact),
                      _Unit(left.inHours % 24, 'HOURS', widget.compact),
                      _Unit(left.inMinutes % 60, 'MIN', widget.compact),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Unit extends StatelessWidget {
  const _Unit(this.value, this.label, this.compact);
  final int value;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: EdgeInsets.symmetric(vertical: compact ? 8 : 12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value.toString().padLeft(2, '0'),
              style: (compact ? text.titleLarge : text.headlineSmall)?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              label,
              style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Short text like "in 3 days" used in lists.
String examCountdownText(Exam e, DateTime now) {
  final days = daysBetween(now, e.dateTime);
  if (e.dateTime.isBefore(now)) return 'Finished';
  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  return 'In $days days';
}
