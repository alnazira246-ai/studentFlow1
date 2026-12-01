import 'package:flutter/material.dart';

import '../app/scope.dart';
import '../models/agenda_item.dart';
import '../app/theme.dart';
import '../services/focus_controller.dart';
import '../widgets/form_fields.dart';

/// Pomodoro / Deep Work / custom focus timer.
class FocusScreen extends StatelessWidget {
  const FocusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final focus = FocusTimerScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Focus')),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: switch (focus.phase) {
            FocusPhase.idle => const _Setup(key: ValueKey('setup')),
            FocusPhase.finished => const _Finished(key: ValueKey('done')),
            _ => const _Running(key: ValueKey('running')),
          },
        ),
      ),
    );
  }
}

class _Setup extends StatefulWidget {
  const _Setup({super.key});

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  FocusPreset _preset = FocusPreset.pomodoro;
  int _customWork = 40;
  int _customBreak = 5;
  bool _custom = false;
  late final _title = TextEditingController(
    text: FocusTimerScope.read(context).title == 'Focus session'
        ? ''
        : FocusTimerScope.read(context).title,
  );

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focus = FocusTimerScope.read(context);
    final text = Theme.of(context).textTheme;
    final work = _custom ? _customWork : _preset.workMinutes;
    final rest = _custom ? _customBreak : _preset.breakMinutes;

    Widget presetCard(
      String name,
      String detail,
      bool selected,
      VoidCallback onTap,
    ) {
      final scheme = Theme.of(context).colorScheme;
      return Expanded(
        child: Card(
          color: selected ? scheme.primaryContainer : null,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Column(
                children: [
                  Text(
                    name,
                    style: text.titleSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    style: text.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'What are you working on?',
            prefixIcon: Icon(Icons.edit_note_rounded),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            presetCard(
              'Pomodoro',
              '25 min · 5 break',
              !_custom && _preset == FocusPreset.pomodoro,
              () => setState(() {
                _custom = false;
                _preset = FocusPreset.pomodoro;
              }),
            ),
            const SizedBox(width: 8),
            presetCard(
              'Deep Work',
              '50 min · 10 break',
              !_custom && _preset == FocusPreset.deepWork,
              () => setState(() {
                _custom = false;
                _preset = FocusPreset.deepWork;
              }),
            ),
            const SizedBox(width: 8),
            presetCard(
              'Custom',
              '$_customWork min · $_customBreak break',
              _custom,
              () => setState(() => _custom = true),
            ),
          ],
        ),
        if (_custom) ...[
          const SizedBox(height: 12),
          ListTile(
            title: const Text('Focus length'),
            trailing: Text('$_customWork min', style: text.titleSmall),
            onTap: () async {
              final v = await showMinutesDialog(
                context,
                _customWork,
                title: 'Focus minutes',
                max: 180,
              );
              if (v != null) setState(() => _customWork = v);
            },
          ),
          ListTile(
            title: const Text('Break length'),
            trailing: Text('$_customBreak min', style: text.titleSmall),
            onTap: () async {
              final v = await showMinutesDialog(
                context,
                _customBreak,
                title: 'Break minutes',
                max: 60,
              );
              if (v != null) setState(() => _customBreak = v);
            },
          ),
        ],
        const SizedBox(height: 32),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          onPressed: () => focus.start(
            work: work,
            rest: rest,
            title: _title.text.trim(),
            taskId: focus.taskId,
            courseId: focus.courseId,
            plannedSessionId: focus.plannedSessionId,
          ),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text('Start $work-minute focus'),
        ),
      ],
    );
  }
}

class _Running extends StatelessWidget {
  const _Running({super.key});

  @override
  Widget build(BuildContext context) {
    final focus = FocusTimerScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final rest = focus.phase == FocusPhase.rest;
    final r = focus.remaining;
    final time =
        '${r.inMinutes.toString().padLeft(2, '0')}:${(r.inSeconds % 60).toString().padLeft(2, '0')}';
    final color = rest
        ? AppColors.of(context).kind(AgendaKind.study)
        : scheme.primary;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Spacer(),
          Text(
            rest ? 'BREAK' : 'FOCUS SESSION',
            style: text.labelLarge?.copyWith(letterSpacing: 2, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            focus.title,
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          Semantics(
            label: '$time remaining',
            liveRegion: false,
            excludeSemantics: true,
            child: Text(
              time,
              style: text.displayLarge?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: focus.progress,
              minHeight: 14,
              color: color,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            rest
                ? 'Session saved. Stretch, drink some water.'
                : 'Stay focused.\nYou\'ve got this.',
            textAlign: TextAlign.center,
            style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (rest) ...[const SizedBox(height: 16), const _Celebrate(size: 64)],
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: rest ? focus.skipBreak : focus.stop,
                  child: Text(rest ? 'Skip break' : 'Stop'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: focus.running ? focus.pause : focus.resume,
                  icon: Icon(
                    focus.running
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  label: Text(focus.running ? 'Pause' : 'Resume'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Finished extends StatelessWidget {
  const _Finished({super.key});

  @override
  Widget build(BuildContext context) {
    final focus = FocusTimerScope.read(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const _Celebrate(size: 120),
          const SizedBox(height: 24),
          Text('Session complete!', style: text.headlineSmall),
          const SizedBox(height: 8),
          Text(
            '${focus.workMinutes} minutes added to your study time.',
            textAlign: TextAlign.center,
            style: text.bodyLarge,
          ),
          const SizedBox(height: 32),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
            onPressed: focus.dismiss,
            child: const Text('Start another'),
          ),
          TextButton(
            onPressed: () {
              focus.dismiss();
              Navigator.pop(context);
            },
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

/// Simple pop-in check mark animation.
class _Celebrate extends StatelessWidget {
  const _Celebrate({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.of(context).success;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.elasticOut,
      builder: (context, v, child) => Transform.scale(scale: v, child: child),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.check_rounded,
          size: size * 0.6,
          color: color,
          semanticLabel: 'Completed',
        ),
      ),
    );
  }
}
