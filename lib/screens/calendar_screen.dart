import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../app/theme.dart';
import '../models/agenda_item.dart';
import '../services/planner.dart';
import '../utils/dates.dart';
import '../widgets/agenda_card.dart';
import '../widgets/class_card.dart';
import '../widgets/empty_state.dart';

/// Month grid with a coloured dot per item type; tap a day to see it.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = startOfDay(DateTime.now());

  void _shiftMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  void _goToday() => setState(() {
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = startOfDay(now);
  });

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final planner = store.planner;
    final now = DateTime.now();
    final items = planner.itemsOn(_selected, now);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          TextButton(onPressed: _goToday, child: const Text('Today')),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous month',
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: () => _shiftMonth(-1),
                      ),
                      Expanded(
                        child: Text(
                          DateFormat('MMMM yyyy').format(_month),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next month',
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: () => _shiftMonth(1),
                      ),
                    ],
                  ),
                  _MonthGrid(
                    month: _month,
                    selected: _selected,
                    planner: planner,
                    onSelect: (d) => setState(() => _selected = d),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _Legend(),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              isSameDay(_selected, now)
                  ? 'Today · ${formatShortDate(_selected)}'
                  : formatLongDate(_selected),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (items.isEmpty)
            const EmptyState(
              icon: Icons.event_available_rounded,
              title: 'Nothing scheduled',
              message: 'Enjoy the free day, or tap + to plan something.',
              compact: true,
            )
          else
            for (final item in items)
              if (item.kind == AgendaKind.classSession)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ClassCard(
                    item: item,
                    onTap: () => Routes.openAgendaItem(context, item),
                    onToggle: () => store.toggleAgendaItem(item, _selected),
                  ),
                )
              else
                AgendaCard(
                  item: item,
                  onTap: () => Routes.openAgendaItem(context, item),
                  onToggle: item.kind == AgendaKind.exam
                      ? null
                      : () => store.toggleAgendaItem(item, _selected),
                ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.month,
    required this.selected,
    required this.planner,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime selected;
  final Planner planner;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final colors = AppColors.of(context);
    final first = DateTime(month.year, month.month);
    final gridStart = first.subtract(Duration(days: first.weekday - 1));
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((first.weekday - 1 + daysInMonth) / 7).ceil();
    final today = DateTime.now();

    return Column(
      children: [
        Row(
          children: [
            for (final d in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: text.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: Builder(
                    builder: (context) {
                      final day = DateTime(
                        gridStart.year,
                        gridStart.month,
                        gridStart.day + r * 7 + c,
                      );
                      final inMonth = day.month == month.month;
                      final isSelected = isSameDay(day, selected);
                      final isToday = isSameDay(day, today);
                      final kinds = inMonth
                          ? planner.kindsOn(day)
                          : <AgendaKind>{};
                      final ordered = AgendaKind.values
                          .where(kinds.contains)
                          .take(4)
                          .toList();
                      return Semantics(
                        button: true,
                        selected: isSelected,
                        label:
                            '${formatLongDate(day)}${kinds.isEmpty ? '' : ', ${kinds.map((k) => k.label).join(', ')}'}',
                        excludeSemantics: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onSelect(day),
                          child: Container(
                            height: 48,
                            margin: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: isSelected ? scheme.primary : null,
                              borderRadius: BorderRadius.circular(12),
                              border: isToday && !isSelected
                                  ? Border.all(
                                      color: scheme.primary,
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${day.day}',
                                  style: text.bodyMedium?.copyWith(
                                    fontWeight: isToday || isSelected
                                        ? FontWeight.w700
                                        : null,
                                    color: isSelected
                                        ? scheme.onPrimary
                                        : inMonth
                                        ? scheme.onSurface
                                        : scheme.outline.withValues(alpha: 0.6),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                SizedBox(
                                  height: 6,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      for (final k in ordered)
                                        Container(
                                          width: 5,
                                          height: 5,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? scheme.onPrimary
                                                : colors.kind(k),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final k in AgendaKind.values)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: colors.kind(k),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(k.label, style: Theme.of(context).textTheme.labelMedium),
            ],
          ),
      ],
    );
  }
}
