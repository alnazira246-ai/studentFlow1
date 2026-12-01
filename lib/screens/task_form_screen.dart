import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../models/enums.dart';
import '../models/task.dart';
import '../services/app_store.dart';
import '../utils/dates.dart';
import '../widgets/form_fields.dart';

/// Add / edit a task or assignment. Only the title is required, so a task
/// can be captured in a few seconds; everything else has a sensible default.
class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({
    super.key,
    this.task,
    this.initialKind = TaskKind.task,
    this.initialCourseId,
  });

  final Task? task;
  final TaskKind initialKind;
  final String? initialCourseId;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title);
  late final _description = TextEditingController(
    text: widget.task?.description,
  );

  late TaskKind _kind = widget.task?.kind ?? widget.initialKind;
  late String? _courseId = widget.task?.courseId ?? widget.initialCourseId;
  late DateTime? _deadline =
      widget.task?.deadline ??
      (widget.initialKind == TaskKind.assignment
          ? atMinutes(DateTime.now().add(const Duration(days: 1)), 23 * 60 + 59)
          : null);
  late Priority _priority = widget.task?.priority ?? Priority.medium;
  late int _minutes = widget.task?.estimatedMinutes ?? 30;
  late int? _reminder = widget.task?.reminderMinutesBefore;
  late TaskStatus _status = widget.task?.status ?? TaskStatus.notStarted;
  late Recurrence _recurrence = widget.task?.recurrence ?? Recurrence.none;

  bool get _editing => widget.task != null;

  static const _reminderOptions = <int?, String>{
    null: 'No reminder',
    0: 'At deadline',
    60: '1 hour before',
    180: '3 hours before',
    1440: '1 day before',
    2880: '2 days before',
  };

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final store = AppScope.read(context);
    final old = widget.task;
    final now = DateTime.now();
    final task = Task(
      id: old?.id ?? newId(),
      title: _title.text.trim(),
      description: _description.text.trim(),
      courseId: _courseId,
      kind: _kind,
      deadline: _deadline,
      priority: _priority,
      estimatedMinutes: _minutes,
      reminderMinutesBefore: _deadline == null ? null : _reminder,
      status: _status,
      recurrence: _deadline == null ? Recurrence.none : _recurrence,
      createdAt: old?.createdAt ?? now,
      completedAt: _status == TaskStatus.completed
          ? (old?.completedAt ?? now)
          : null,
    );
    await store.saveTask(task);
    if (task.hasReminder && !store.remindersEnabled) {
      await store.setRemindersEnabled(true);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final deadline = _deadline;
    return FormScaffold(
      title: _editing
          ? 'Edit ${_kind.label.toLowerCase()}'
          : 'New ${_kind.label.toLowerCase()}',
      formKey: _formKey,
      onSave: _save,
      children: [
        SegmentedButton<TaskKind>(
          segments: const [
            ButtonSegment(
              value: TaskKind.task,
              label: Text('Task'),
              icon: Icon(Icons.check_circle_outline),
            ),
            ButtonSegment(
              value: TaskKind.assignment,
              label: Text('Assignment'),
              icon: Icon(Icons.assignment_outlined),
            ),
          ],
          selected: {_kind},
          onSelectionChanged: (s) => setState(() => _kind = s.first),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _title,
          autofocus: !_editing,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(labelText: 'Title'),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Please enter a title' : null,
          onFieldSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 12),
        CourseDropdown(
          courses: store.courses,
          value: _courseId,
          onChanged: (v) => setState(() => _courseId = v),
        ),
        const FieldLabel('Deadline'),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: DatePickerField(
                label: 'Date',
                value: deadline,
                onChanged: (d) => setState(
                  () => _deadline = atMinutes(
                    d,
                    deadline == null ? 23 * 60 + 59 : minutesOfDay(deadline),
                  ),
                ),
                onClear: () => setState(() => _deadline = null),
              ),
            ),
            if (deadline != null) ...[
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TimePickerField(
                  label: 'Time',
                  minutes: minutesOfDay(deadline),
                  onChanged: (m) =>
                      setState(() => _deadline = atMinutes(deadline, m)),
                ),
              ),
            ],
          ],
        ),
        const FieldLabel('Priority'),
        SegmentedButton<Priority>(
          segments: [
            for (final p in Priority.values)
              ButtonSegment(value: p, label: Text(p.label)),
          ],
          selected: {_priority},
          onSelectionChanged: (s) => setState(() => _priority = s.first),
        ),
        const FieldLabel('Estimated time'),
        DurationChips(
          minutes: _minutes,
          onChanged: (m) => setState(() => _minutes = m),
        ),
        if (deadline != null) ...[
          const FieldLabel('Reminder and repeat'),
          DropdownButtonFormField<int?>(
            initialValue: _reminderOptions.containsKey(_reminder)
                ? _reminder
                : null,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.notifications_outlined, size: 20),
            ),
            items: [
              for (final e in _reminderOptions.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _reminder = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<Recurrence>(
            initialValue: _recurrence,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.repeat_rounded, size: 20),
            ),
            items: [
              for (final r in Recurrence.values)
                DropdownMenuItem(value: r, child: Text(r.label)),
            ],
            onChanged: (v) =>
                setState(() => _recurrence = v ?? Recurrence.none),
          ),
        ],
        if (_editing) ...[
          const FieldLabel('Status'),
          SegmentedButton<TaskStatus>(
            segments: [
              for (final s in TaskStatus.values)
                ButtonSegment(
                  value: s,
                  label: Text(s.label, textAlign: TextAlign.center),
                ),
            ],
            selected: {_status},
            onSelectionChanged: (s) => setState(() => _status = s.first),
          ),
        ],
        const FieldLabel('Notes'),
        TextFormField(
          controller: _description,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Optional details'),
        ),
        if (_editing && !widget.task!.isCompleted) ...[
          const SizedBox(height: 20),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () {
              Navigator.pop(context);
              Routes.focusOn(context, task: widget.task);
            },
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Start focus session'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () {
              Navigator.pop(context);
              Routes.sessionForm(context, forTask: widget.task);
            },
            icon: const Icon(Icons.event_available_outlined),
            label: const Text('Plan a study session'),
          ),
        ],
        if (_editing)
          DeleteButton(
            label: 'Delete ${_kind.label.toLowerCase()}',
            confirmText: '"${widget.task!.title}" will be removed.',
            onConfirmed: () {
              store.deleteTask(widget.task!.id);
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
