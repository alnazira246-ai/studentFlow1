import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../models/study_session.dart';
import '../models/task.dart';
import '../services/app_store.dart';
import '../utils/dates.dart';
import '../widgets/form_fields.dart';

/// Plan a study session for a specific time.
class SessionFormScreen extends StatefulWidget {
  const SessionFormScreen({super.key, this.session, this.forTask});
  final StudySession? session;
  final Task? forTask;

  @override
  State<SessionFormScreen> createState() => _SessionFormScreenState();
}

class _SessionFormScreenState extends State<SessionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(
    text: widget.session?.title ?? widget.forTask?.title ?? '',
  );
  late String? _courseId = widget.session?.courseId ?? widget.forTask?.courseId;
  late final String? _taskId = widget.session?.taskId ?? widget.forTask?.id;
  late DateTime _start = widget.session?.start ?? _nextHalfHour();
  late int _minutes = widget.session?.plannedMinutes ?? 45;
  late bool _reminder = widget.session?.reminder ?? true;
  late bool _completed = widget.session?.completed ?? false;

  static DateTime _nextHalfHour() {
    final now = DateTime.now();
    final m = ((minutesOfDay(now) ~/ 30) + 1) * 30;
    return atMinutes(now, m.clamp(0, 23 * 60 + 30));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final store = AppScope.read(context);
    final old = widget.session;
    await store.saveSession(
      StudySession(
        id: old?.id ?? newId(),
        title: _title.text.trim().isEmpty
            ? 'Study session'
            : _title.text.trim(),
        courseId: _courseId,
        taskId: _taskId,
        start: _start,
        plannedMinutes: _minutes,
        actualMinutes: old?.actualMinutes ?? 0,
        completed: _completed,
        reminder: _reminder,
      ),
    );
    if (_reminder && !store.remindersEnabled) {
      await store.setRemindersEnabled(true);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final editing = widget.session != null;
    return FormScaffold(
      title: editing ? 'Edit study session' : 'New study session',
      formKey: _formKey,
      onSave: _save,
      children: [
        TextFormField(
          controller: _title,
          autofocus: !editing && widget.forTask == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'What will you study?',
            hintText: 'e.g. Chapter 2 revision',
          ),
        ),
        const SizedBox(height: 12),
        CourseDropdown(
          courses: store.courses,
          value: _courseId,
          onChanged: (v) => setState(() => _courseId = v),
        ),
        const FieldLabel('When'),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: DatePickerField(
                label: 'Date',
                value: _start,
                onChanged: (d) =>
                    setState(() => _start = atMinutes(d, minutesOfDay(_start))),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: TimePickerField(
                label: 'Start',
                minutes: minutesOfDay(_start),
                onChanged: (m) => setState(() => _start = atMinutes(_start, m)),
              ),
            ),
          ],
        ),
        const FieldLabel('Duration'),
        DurationChips(
          minutes: _minutes,
          options: const [25, 45, 50, 60, 90],
          onChanged: (m) => setState(() => _minutes = m),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Remind me 10 minutes before'),
          value: _reminder,
          onChanged: (v) => setState(() => _reminder = v),
        ),
        if (editing)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Completed'),
            value: _completed,
            onChanged: (v) => setState(() => _completed = v),
          ),
        if (editing && !_completed) ...[
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () {
              Navigator.pop(context);
              Routes.focusOn(context, session: widget.session);
            },
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start now with focus timer'),
          ),
        ],
        if (editing)
          DeleteButton(
            label: 'Delete session',
            confirmText: 'This study session will be removed.',
            onConfirmed: () {
              store.deleteSession(widget.session!.id);
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
