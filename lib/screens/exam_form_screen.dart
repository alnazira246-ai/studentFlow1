import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../models/enums.dart';
import '../models/exam.dart';
import '../services/app_store.dart';
import '../utils/dates.dart';
import '../widgets/empty_state.dart';
import '../widgets/form_fields.dart';

class ExamFormScreen extends StatefulWidget {
  const ExamFormScreen({super.key, this.exam, this.initialCourseId});
  final Exam? exam;
  final String? initialCourseId;

  @override
  State<ExamFormScreen> createState() => _ExamFormScreenState();
}

class _ExamFormScreenState extends State<ExamFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late String? _courseId = widget.exam?.courseId ?? widget.initialCourseId;
  late ExamType _type = widget.exam?.type ?? ExamType.cat;
  late DateTime _date =
      widget.exam?.dateTime ??
      atMinutes(DateTime.now().add(const Duration(days: 7)), 9 * 60);
  late int _minutes = widget.exam?.durationMinutes ?? 120;
  late final _venue = TextEditingController(text: widget.exam?.venue);
  late final _notes = TextEditingController(text: widget.exam?.notes);

  @override
  void dispose() {
    _venue.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await AppScope.read(context).saveExam(
      Exam(
        id: widget.exam?.id ?? newId(),
        courseId: _courseId!,
        type: _type,
        dateTime: _date,
        durationMinutes: _minutes,
        venue: _venue.text.trim(),
        notes: _notes.text.trim(),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    if (store.courses.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('New exam')),
        body: EmptyState(
          icon: Icons.menu_book_rounded,
          title: 'Add a course first',
          message: 'Exams belong to a course.',
          actionLabel: 'Add course',
          onAction: () => Routes.courseForm(context),
        ),
      );
    }
    return FormScaffold(
      title: widget.exam == null ? 'New exam' : 'Edit exam',
      formKey: _formKey,
      onSave: _save,
      children: [
        CourseDropdown(
          courses: store.courses,
          value: _courseId,
          allowNone: false,
          validator: (v) => v == null ? 'Choose a course' : null,
          onChanged: (v) => setState(() => _courseId = v),
        ),
        const FieldLabel('Type'),
        Wrap(
          spacing: 8,
          children: [
            for (final t in ExamType.values)
              ChoiceChip(
                label: Text(t.label),
                selected: t == _type,
                onSelected: (_) => setState(() => _type = t),
              ),
          ],
        ),
        const FieldLabel('When'),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: DatePickerField(
                label: 'Date',
                value: _date,
                onChanged: (d) =>
                    setState(() => _date = atMinutes(d, minutesOfDay(_date))),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: TimePickerField(
                label: 'Time',
                minutes: minutesOfDay(_date),
                onChanged: (m) => setState(() => _date = atMinutes(_date, m)),
              ),
            ),
          ],
        ),
        const FieldLabel('Duration'),
        DurationChips(
          minutes: _minutes,
          options: const [30, 60, 90, 120, 180],
          onChanged: (m) => setState(() => _minutes = m),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _venue,
          decoration: const InputDecoration(
            labelText: 'Venue',
            prefixIcon: Icon(Icons.location_on_outlined, size: 20),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _notes,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Notes',
            hintText: 'Topics to revise',
          ),
        ),
        if (widget.exam != null)
          DeleteButton(
            label: 'Delete exam',
            confirmText: 'This exam will be removed.',
            onConfirmed: () {
              store.deleteExam(widget.exam!.id);
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
