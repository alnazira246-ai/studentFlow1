import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/scope.dart';
import '../models/class_schedule.dart';
import '../services/app_store.dart';
import '../utils/dates.dart';
import '../widgets/empty_state.dart';
import '../widgets/form_fields.dart';

/// Add / edit a weekly class.
class ClassFormScreen extends StatefulWidget {
  const ClassFormScreen({super.key, this.item, this.initialCourseId});
  final ClassSchedule? item;
  final String? initialCourseId;

  @override
  State<ClassFormScreen> createState() => _ClassFormScreenState();
}

class _ClassFormScreenState extends State<ClassFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late String? _courseId = widget.item?.courseId ?? widget.initialCourseId;
  late int _weekday =
      widget.item?.weekday ?? DateTime.now().weekday.clamp(1, 5);
  late int _start = widget.item?.startMinutes ?? 8 * 60;
  late int _end = widget.item?.endMinutes ?? 10 * 60;
  late final _room = TextEditingController(text: widget.item?.room);
  String? _timeError;

  @override
  void dispose() {
    _room.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(
      () => _timeError = _end <= _start
          ? 'End time must be after start time'
          : null,
    );
    if (!_formKey.currentState!.validate() || _timeError != null) return;
    final store = AppScope.read(context);
    final old = widget.item;
    await store.saveClass(
      ClassSchedule(
        id: old?.id ?? newId(),
        courseId: _courseId!,
        weekday: _weekday,
        startMinutes: _start,
        endMinutes: _end,
        room: _room.text.trim(),
        attendedDays: old?.attendedDays ?? const {},
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final courses = store.courses;
    if (courses.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('New class')),
        body: EmptyState(
          icon: Icons.menu_book_rounded,
          title: 'Add a course first',
          message: 'Classes belong to a course. Create one, then come back.',
          actionLabel: 'Add course',
          onAction: () => Routes.courseForm(context),
        ),
      );
    }
    return FormScaffold(
      title: widget.item == null ? 'New class' : 'Edit class',
      formKey: _formKey,
      onSave: _save,
      children: [
        CourseDropdown(
          courses: courses,
          value: _courseId,
          allowNone: false,
          validator: (v) => v == null ? 'Choose a course' : null,
          onChanged: (v) => setState(() {
            _courseId = v;
            final room = store.course(v)?.room ?? '';
            if (_room.text.isEmpty && room.isNotEmpty) _room.text = room;
          }),
        ),
        const FieldLabel('Day'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var d = 1; d <= 7; d++)
              ChoiceChip(
                label: Text(weekdayNames[d - 1].substring(0, 3)),
                tooltip: weekdayNames[d - 1],
                selected: _weekday == d,
                onSelected: (_) => setState(() => _weekday = d),
              ),
          ],
        ),
        const FieldLabel('Time'),
        Row(
          children: [
            Expanded(
              child: TimePickerField(
                label: 'Start',
                minutes: _start,
                onChanged: (m) => setState(() {
                  final length = _end - _start;
                  _start = m;
                  _end = (m + (length > 0 ? length : 60)).clamp(0, 24 * 60 - 1);
                }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TimePickerField(
                label: 'End',
                minutes: _end,
                onChanged: (m) => setState(() => _end = m),
              ),
            ),
          ],
        ),
        if (_timeError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 12),
            child: Text(
              _timeError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _room,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Room',
            prefixIcon: Icon(Icons.location_on_outlined, size: 20),
          ),
        ),
        if (widget.item != null)
          DeleteButton(
            label: 'Delete class',
            confirmText:
                'This weekly class will be removed from your timetable.',
            onConfirmed: () {
              store.deleteClass(widget.item!.id);
              Navigator.pop(context);
            },
          ),
      ],
    );
  }
}
