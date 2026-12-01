import 'package:flutter/material.dart';

import '../app/scope.dart';
import '../models/student.dart';
import '../widgets/section_header.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final s = store.student;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                radius: 26,
                child: Text(
                  s.name.isEmpty ? '?' : s.name[0].toUpperCase(),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              title: Text(
                s.name,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              subtitle: Text(
                [s.program, s.semester].where((e) => e.isNotEmpty).join('\n'),
              ),
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => _editProfile(context, s),
            ),
          ),
          const SectionHeader('Preferences'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Reminders'),
                  subtitle: const Text(
                    'Classes, deadlines, exams and study sessions',
                  ),
                  value: store.remindersEnabled,
                  onChanged: (v) async {
                    final on = await store.setRemindersEnabled(v);
                    if (v && !on && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Notifications are blocked. Allow them in your phone settings.',
                          ),
                        ),
                      );
                    }
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Appearance'),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('System'),
                              icon: Icon(Icons.brightness_auto_outlined),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('Light'),
                              icon: Icon(Icons.light_mode_outlined),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('Dark'),
                              icon: Icon(Icons.dark_mode_outlined),
                            ),
                          ],
                          selected: {store.themeMode},
                          onSelectionChanged: (m) =>
                              store.setThemeMode(m.first),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SectionHeader('Data'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded),
                  title: const Text('Load sample data'),
                  subtitle: const Text(
                    'Replace everything with the demo semester',
                  ),
                  onTap: () => _confirm(
                    context,
                    'Load sample data?',
                    'All your current data will be replaced.',
                    store.resetToSampleData,
                  ),
                ),
                ListTile(
                  leading: Icon(
                    Icons.delete_sweep_outlined,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: const Text('Start fresh'),
                  subtitle: const Text('Delete all courses, tasks and history'),
                  onTap: () => _confirm(
                    context,
                    'Delete all data?',
                    'This cannot be undone.',
                    store.clearAllData,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              'StudentFlow 1.0 · Your data stays on this device',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirm(
    BuildContext context,
    String title,
    String body,
    Future<void> Function() action,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (ok == true) await action();
  }

  Future<void> _editProfile(BuildContext context, Student s) async {
    final name = TextEditingController(text: s.name);
    final program = TextEditingController(text: s.program);
    final semester = TextEditingController(text: s.semester);
    final formKey = GlobalKey<FormState>();
    final store = AppScope.read(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your profile'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: program,
                decoration: const InputDecoration(labelText: 'Program'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: semester,
                decoration: const InputDecoration(labelText: 'Semester'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              store.updateStudent(
                Student(
                  name: name.text.trim(),
                  program: program.text.trim(),
                  semester: semester.text.trim(),
                ),
              );
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
