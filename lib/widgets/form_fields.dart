import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../models/course.dart';
import '../utils/dates.dart';

/// Label above a group of form controls.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8, left: 2),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

/// Tappable field that opens the date picker.
class DatePickerField extends StatelessWidget {
  const DatePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.onClear,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return _PickerBox(
      icon: Icons.calendar_today_rounded,
      label: label,
      value: value == null ? 'None' : formatShortDate(value!),
      onClear: value == null ? null : onClear,
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: DateTime(now.year - 2),
          lastDate: DateTime(now.year + 3),
        );
        if (picked != null) onChanged(picked);
      },
    );
  }
}

/// Tappable field that opens the time picker. Value is minutes of day.
class TimePickerField extends StatelessWidget {
  const TimePickerField({
    super.key,
    required this.label,
    required this.minutes,
    required this.onChanged,
  });

  final String label;
  final int minutes;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return _PickerBox(
      icon: Icons.schedule_rounded,
      label: label,
      value: formatMinutesOfDay(minutes),
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
        );
        if (picked != null) onChanged(picked.hour * 60 + picked.minute);
      },
    );
  }
}

class _PickerBox extends StatelessWidget {
  const _PickerBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, size: 20),
          suffixIcon: onClear == null
              ? null
              : IconButton(
                  tooltip: 'Clear $label',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: onClear,
                ),
        ),
        child: Text(value, style: Theme.of(context).textTheme.bodyLarge),
      ),
    );
  }
}

/// Quick duration choice: common values as chips plus a custom option.
class DurationChips extends StatelessWidget {
  const DurationChips({
    super.key,
    required this.minutes,
    required this.onChanged,
    this.options = const [15, 30, 45, 60, 90, 120],
  });

  final int minutes;
  final ValueChanged<int> onChanged;
  final List<int> options;

  @override
  Widget build(BuildContext context) {
    final isCustom = !options.contains(minutes);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final m in options)
          ChoiceChip(
            label: Text(formatDuration(m)),
            selected: m == minutes,
            onSelected: (_) => onChanged(m),
          ),
        ChoiceChip(
          label: Text(isCustom ? formatDuration(minutes) : 'Custom'),
          selected: isCustom,
          avatar: isCustom ? null : const Icon(Icons.edit_rounded, size: 16),
          onSelected: (_) async {
            final v = await showMinutesDialog(context, minutes);
            if (v != null) onChanged(v);
          },
        ),
      ],
    );
  }
}

/// Small dialog for typing a number of minutes.
Future<int?> showMinutesDialog(
  BuildContext context,
  int initial, {
  String title = 'Duration in minutes',
  int max = 600,
}) {
  final controller = TextEditingController(text: '$initial');
  final formKey = GlobalKey<FormState>();
  return showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'min'),
          validator: (v) {
            final n = int.tryParse(v ?? '');
            if (n == null || n < 1 || n > max) return 'Enter 1 to $max';
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.pop(context, int.parse(controller.text));
            }
          },
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// Dropdown for choosing a course; optional "No course" entry and an
/// "Add new course" entry that opens the course form and selects the result.
class CourseDropdown extends StatelessWidget {
  const CourseDropdown({
    super.key,
    required this.courses,
    required this.value,
    required this.onChanged,
    this.allowNone = true,
    this.validator,
  });

  final List<Course> courses;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool allowNone;
  final FormFieldValidator<String?>? validator;

  static const _addNew = '__add_new_course__';

  @override
  Widget build(BuildContext context) {
    final valid = courses.any((c) => c.id == value) ? value : null;
    return DropdownButtonFormField<String?>(
      // Re-create when the value changes from outside (new course added).
      key: ValueKey('course-$valid-${courses.length}'),
      initialValue: valid,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Course',
        prefixIcon: Icon(Icons.menu_book_rounded, size: 20),
      ),
      validator: validator,
      items: [
        if (allowNone)
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('No course'),
          ),
        for (final c in courses)
          DropdownMenuItem<String?>(
            value: c.id,
            child: Row(
              children: [
                CircleAvatar(radius: 6, backgroundColor: c.color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${c.code} · ${c.name}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        DropdownMenuItem<String?>(
          value: _addNew,
          child: Row(
            children: [
              Icon(
                Icons.add_rounded,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Add new course',
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ],
          ),
        ),
      ],
      onChanged: (v) async {
        if (v != _addNew) return onChanged(v);
        final id = await Routes.courseForm(context);
        onChanged(id ?? valid);
      },
    );
  }
}

/// Bottom "Delete" button for edit screens, with confirmation.
class DeleteButton extends StatelessWidget {
  const DeleteButton({
    super.key,
    required this.label,
    required this.confirmText,
    required this.onConfirmed,
  });

  final String label;
  final String confirmText;
  final VoidCallback onConfirmed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.error,
          side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
          minimumSize: const Size.fromHeight(48),
        ),
        icon: const Icon(Icons.delete_outline_rounded),
        label: Text(label),
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text('$label?'),
              content: Text(confirmText),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: scheme.error),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
          if (ok == true) onConfirmed();
        },
      ),
    );
  }
}

/// Standard scaffold for add/edit screens: scrollable form + Save button.
class FormScaffold extends StatelessWidget {
  const FormScaffold({
    super.key,
    required this.title,
    required this.formKey,
    required this.onSave,
    required this.children,
  });

  final String title;
  final GlobalKey<FormState> formKey;
  final VoidCallback onSave;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(onPressed: onSave, child: const Text('Save')),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: formKey,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
