import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app/scope.dart';
import '../models/course.dart';
import '../services/app_store.dart';
import '../services/course_parser.dart';
import '../services/text_reader.dart';
import '../widgets/empty_state.dart';

/// Add courses from a photo of a course list, registration slip or
/// timetable. Text is read on the device, then the student checks the
/// courses before they are added.
class CourseScanScreen extends StatefulWidget {
  const CourseScanScreen({super.key});

  @override
  State<CourseScanScreen> createState() => _CourseScanScreenState();
}

class _Draft {
  _Draft(ParsedCourse p, {required this.exists})
    : code = TextEditingController(text: p.code),
      name = TextEditingController(text: p.name),
      lecturer = p.lecturer,
      credits = p.creditHours,
      selected = !exists;

  final TextEditingController code;
  final TextEditingController name;
  final String lecturer;
  final int? credits;
  final bool exists;
  bool selected;

  void dispose() {
    code.dispose();
    name.dispose();
  }
}

class _CourseScanScreenState extends State<CourseScanScreen> {
  bool _busy = false;
  String? _message;
  List<_Draft>? _drafts;

  @override
  void dispose() {
    for (final d in _drafts ?? const <_Draft>[]) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _fromImage(ImageSource source) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2400,
      );
      if (file == null) {
        setState(() => _busy = false);
        return;
      }
      final text = await TextReader().readImage(file.path);
      _show(text);
    } catch (e) {
      setState(() {
        _busy = false;
        _message = 'Could not read the photo. Try again with better light.';
      });
    }
  }

  Future<void> _fromText() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => const _PasteDialog(),
    );
    if (text != null && text.trim().isNotEmpty) _show(text);
  }

  void _show(String text) {
    final existing = AppScope.read(
      context,
    ).courses.map((c) => c.code.replaceAll(' ', '').toUpperCase()).toSet();
    final parsed = parseCourses(text);
    setState(() {
      _busy = false;
      for (final d in _drafts ?? const <_Draft>[]) {
        d.dispose();
      }
      _drafts = [
        for (final p in parsed)
          _Draft(p, exists: existing.contains(p.code.replaceAll(' ', ''))),
      ];
      _message = parsed.isEmpty
          ? 'No course codes found. Make sure codes like "ACS 114" are clear in the photo.'
          : null;
    });
  }

  Future<void> _addSelected() async {
    final store = AppScope.read(context);
    final chosen = _drafts!
        .where((d) => d.selected && d.code.text.trim().isNotEmpty)
        .toList();
    final used = store.courses.map((c) => c.colorValue).toList();
    var colorIndex = 0;
    int nextColor() {
      final free = courseColors.where((c) => !used.contains(c)).toList();
      final c = free.isNotEmpty
          ? free.first
          : courseColors[colorIndex++ % courseColors.length];
      used.add(c);
      return c;
    }

    for (final d in chosen) {
      final name = d.name.text.trim();
      await store.saveCourse(
        Course(
          id: newId(),
          code: d.code.text.trim().toUpperCase(),
          name: name.isEmpty ? d.code.text.trim().toUpperCase() : name,
          lecturer: d.lecturer,
          colorValue: nextColor(),
          iconKey: guessCourseIcon(name),
          creditHours: d.credits ?? 3,
        ),
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Added ${chosen.length} ${chosen.length == 1 ? 'course' : 'courses'}',
        ),
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final drafts = _drafts;
    final selectedCount = drafts?.where((d) => d.selected).length ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan courses')),
      bottomNavigationBar: drafts == null || drafts.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: selectedCount == 0 ? null : _addSelected,
                  child: Text(
                    selectedCount == 1
                        ? 'Add 1 course'
                        : 'Add $selectedCount courses',
                  ),
                ),
              ),
            ),
      body: _busy
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Reading courses…'),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (drafts == null)
                  const EmptyState(
                    icon: Icons.document_scanner_outlined,
                    title: 'Add courses from a photo',
                    message:
                        'Take a clear photo of your course list, registration slip or timetable. '
                        'The text is read on your phone, and you check everything before it is added.',
                  ),
                _SourceButtons(
                  compact: drafts != null,
                  onCamera: () => _fromImage(ImageSource.camera),
                  onGallery: () => _fromImage(ImageSource.gallery),
                  onText: _fromText,
                ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      _message!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (drafts != null && drafts.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                    child: Text(
                      'Found ${drafts.length} ${drafts.length == 1 ? 'course' : 'courses'}. Check and edit before adding.',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final d in drafts)
                    _DraftCard(draft: d, onChanged: () => setState(() {})),
                ],
              ],
            ),
    );
  }
}

class _SourceButtons extends StatelessWidget {
  const _SourceButtons({
    required this.compact,
    required this.onCamera,
    required this.onGallery,
    required this.onText,
  });

  final bool compact;
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onText;

  @override
  Widget build(BuildContext context) {
    if (compact) {
      return Wrap(
        spacing: 8,
        alignment: WrapAlignment.center,
        children: [
          ActionChip(
            avatar: const Icon(Icons.photo_camera_outlined),
            label: const Text('Camera'),
            onPressed: onCamera,
          ),
          ActionChip(
            avatar: const Icon(Icons.photo_library_outlined),
            label: const Text('Gallery'),
            onPressed: onGallery,
          ),
          ActionChip(
            avatar: const Icon(Icons.content_paste_rounded),
            label: const Text('Paste'),
            onPressed: onText,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: onCamera,
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Take photo'),
        ),
        const SizedBox(height: 10),
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: onGallery,
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Choose from gallery'),
        ),
        const SizedBox(height: 10),
        TextButton.icon(
          onPressed: onText,
          icon: const Icon(Icons.content_paste_rounded),
          label: const Text('Paste text instead'),
        ),
      ],
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({required this.draft, required this.onChanged});
  final _Draft draft;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: draft.selected,
                onChanged: draft.exists
                    ? null
                    : (v) {
                        draft.selected = v ?? false;
                        onChanged();
                      },
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: draft.code,
                      enabled: !draft.exists,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Code',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: draft.name,
                      enabled: !draft.exists,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Course name',
                        isDense: true,
                      ),
                    ),
                    if (draft.exists ||
                        draft.lecturer.isNotEmpty ||
                        draft.credits != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 4),
                        child: Text(
                          draft.exists
                              ? 'Already in your courses'
                              : [
                                  if (draft.lecturer.isNotEmpty) draft.lecturer,
                                  if (draft.credits != null)
                                    '${draft.credits} credit hours',
                                ].join(' · '),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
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
  }
}

/// Owns its text controller so it is disposed only after the dialog's
/// closing animation has finished.
class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Paste course list'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 5,
        maxLines: 10,
        decoration: const InputDecoration(
          hintText: 'One course per line, e.g.\nACS 114 Object-Oriented Programming',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Find courses'),
        ),
      ],
    );
  }
}
