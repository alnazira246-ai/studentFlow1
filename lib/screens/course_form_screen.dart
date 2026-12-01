import 'package:flutter/material.dart';

import '../app/scope.dart';
import '../models/class_schedule.dart';
import '../models/course.dart';
import '../services/app_store.dart';
import '../utils/dates.dart';
import '../widgets/form_fields.dart';
import 'course_scan_screen.dart';

class CourseFormScreen extends StatefulWidget {
  const CourseFormScreen({super.key, this.course});
  final Course? course;

  @override
  State<CourseFormScreen> createState() => _CourseFormScreenState();
}

class _CourseFormScreenState extends State<CourseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _code = TextEditingController(text: widget.course?.code);
  late final _name = TextEditingController(text: widget.course?.name);
  late final _lecturer = TextEditingController(text: widget.course?.lecturer);
  late final _room = TextEditingController(text: widget.course?.room);
  late int _color = widget.course?.colorValue ?? _nextColor();
  late String _icon = widget.course?.iconKey ?? 'book';
  late int _credits = widget.course?.creditHours ?? 3;

  /// Weekly class times edited together with the course.
  late final List<_Slot> _slots = widget.course == null
      ? []
      : [
          for (final c in AppScope.read(
            context,
          ).classes.where((c) => c.courseId == widget.course!.id))
            _Slot(c.weekday, c.startMinutes, c.endMinutes, existing: c),
        ];
  bool _showSlotErrors = false;

  void _addSlot() {
    final last = _slots.isEmpty ? null : _slots.last;
    setState(
      () => _slots.add(
        _Slot(
          last == null ? 1 : (last.weekday % 7) + 1,
          last?.start ?? 8 * 60,
          last?.end ?? 10 * 60,
        ),
      ),
    );
  }

  int _nextColor() {
    final used = AppScope.read(
      context,
    ).courses.map((c) => c.colorValue).toSet();
    return courseColors.firstWhere(
      (c) => !used.contains(c),
      orElse: () => courseColors.first,
    );
  }

  @override
  void dispose() {
    for (final c in [_code, _name, _lecturer, _room]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final slotsOk = _slots.every((s) => s.end > s.start);
    setState(() => _showSlotErrors = !slotsOk);
    if (!_formKey.currentState!.validate() || !slotsOk) return;
    final store = AppScope.read(context);
    final c = Course(
      id: widget.course?.id ?? newId(),
      code: _code.text.trim().toUpperCase(),
      name: _name.text.trim(),
      lecturer: _lecturer.text.trim(),
      room: _room.text.trim(),
      colorValue: _color,
      iconKey: _icon,
      creditHours: _credits,
    );
    await store.saveCourse(c);

    // Remove class times the student deleted, then save the rest.
    final keep = _slots.map((s) => s.existing?.id).whereType<String>().toSet();
    for (final old in store.classes.where((k) => k.courseId == c.id).toList()) {
      if (!keep.contains(old.id)) await store.deleteClass(old.id);
    }
    for (final s in _slots) {
      final old = s.existing;
      await store.saveClass(
        ClassSchedule(
          id: old?.id ?? newId(),
          courseId: c.id,
          weekday: s.weekday,
          startMinutes: s.start,
          endMinutes: s.end,
          room:
              (old != null &&
                  old.room.isNotEmpty &&
                  old.room != widget.course?.room)
              ? old.room
              : c.room,
          attendedDays: old?.attendedDays ?? const {},
        ),
      );
    }
    if (mounted) Navigator.pop(context, c.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FormScaffold(
      title: widget.course == null ? 'New course' : 'Edit course',
      formKey: _formKey,
      onSave: _save,
      children: [
        if (widget.course == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Card(
              color: scheme.secondaryContainer,
              child: ListTile(
                leading: Icon(
                  Icons.document_scanner_outlined,
                  color: scheme.onSecondaryContainer,
                ),
                title: Text(
                  'Have a course list?',
                  style: TextStyle(color: scheme.onSecondaryContainer),
                ),
                subtitle: Text(
                  'Scan it from a photo and add all courses at once.',
                  style: TextStyle(color: scheme.onSecondaryContainer),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSecondaryContainer,
                ),
                onTap: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const CourseScanScreen()),
                ),
              ),
            ),
          ),
        TextFormField(
          controller: _code,
          autofocus: widget.course == null,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Course code',
            hintText: 'e.g. ACS 114',
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Enter the course code' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Course name'),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Enter the course name' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _lecturer,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Lecturer',
            prefixIcon: Icon(Icons.person_outline, size: 20),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _room,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Room',
            prefixIcon: Icon(Icons.location_on_outlined, size: 20),
          ),
        ),
        const FieldLabel('Class times'),
        for (final (i, s) in _slots.indexed)
          _SlotRow(
            key: ObjectKey(s),
            slot: s,
            showError: _showSlotErrors && s.end <= s.start,
            onChanged: () => setState(() {}),
            onRemove: () => setState(() => _slots.removeAt(i)),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _addSlot,
            icon: const Icon(Icons.add_rounded),
            label: Text(_slots.isEmpty ? 'Add class time' : 'Add another time'),
          ),
        ),
        const FieldLabel('Credit hours'),
        Row(
          children: [
            IconButton.filledTonal(
              tooltip: 'Fewer credit hours',
              onPressed: _credits > 1 ? () => setState(() => _credits--) : null,
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
              width: 48,
              child: Text(
                '$_credits',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'More credit hours',
              onPressed: _credits < 10
                  ? () => setState(() => _credits++)
                  : null,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        const FieldLabel('Colour'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in courseColors)
              Semantics(
                button: true,
                selected: c == _color,
                label: 'Colour option',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _color = c),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: c == _color
                          ? Border.all(color: scheme.onSurface, width: 3)
                          : null,
                    ),
                    child: c == _color
                        ? const Icon(Icons.check_rounded, color: Colors.white)
                        : null,
                  ),
                ),
              ),
          ],
        ),
        const FieldLabel('Icon'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final e in courseIcons.entries)
              ChoiceChip(
                label: Icon(e.value, size: 20),
                tooltip: e.key,
                selected: e.key == _icon,
                showCheckmark: false,
                onSelected: (_) => setState(() => _icon = e.key),
              ),
          ],
        ),
        if (widget.course != null)
          DeleteButton(
            label: 'Delete course',
            confirmText:
                'Its classes and exams will be deleted too. Tasks are kept without a course.',
            onConfirmed: () {
              AppScope.read(context).deleteCourse(widget.course!.id);
              Navigator.of(context).popUntil((r) => r.isFirst);
            },
          ),
      ],
    );
  }
}

/// One weekly class time being edited in the course form.
class _Slot {
  _Slot(this.weekday, this.start, this.end, {this.existing});
  int weekday;
  int start;
  int end;
  final ClassSchedule? existing;
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({
    super.key,
    required this.slot,
    required this.showError,
    required this.onChanged,
    required this.onRemove,
  });

  final _Slot slot;
  final bool showError;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: slot.weekday,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Day',
                        isDense: true,
                      ),
                      items: [
                        for (var d = 1; d <= 7; d++)
                          DropdownMenuItem(
                            value: d,
                            child: Text(weekdayNames[d - 1]),
                          ),
                      ],
                      onChanged: (v) {
                        slot.weekday = v ?? slot.weekday;
                        onChanged();
                      },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove this class time',
                    onPressed: onRemove,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TimePickerField(
                        label: 'Start',
                        minutes: slot.start,
                        onChanged: (m) {
                          final length = slot.end - slot.start;
                          slot.start = m;
                          slot.end = (m + (length > 0 ? length : 60)).clamp(
                            0,
                            24 * 60 - 1,
                          );
                          onChanged();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TimePickerField(
                        label: 'End',
                        minutes: slot.end,
                        onChanged: (m) {
                          slot.end = m;
                          onChanged();
                        },
                      ),
                    ),
                  ],
                ),
              ),
              if (showError)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Text(
                    'End time must be after start time',
                    style: TextStyle(color: scheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
