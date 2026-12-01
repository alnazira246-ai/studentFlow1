import 'dart:async';

import 'package:flutter/foundation.dart';

import 'app_store.dart';

enum FocusPhase { idle, work, rest, finished }

class FocusPreset {
  const FocusPreset(this.name, this.workMinutes, this.breakMinutes);
  final String name;
  final int workMinutes;
  final int breakMinutes;

  static const pomodoro = FocusPreset('Pomodoro', 25, 5);
  static const deepWork = FocusPreset('Deep Work', 50, 10);
}

/// Runs the focus timer. Lives above the navigator so a session keeps
/// running when the student leaves the Focus screen.
///
/// Time is measured against a target end time rather than by counting
/// ticks, so it stays correct even if ticks are delayed.
class FocusController extends ChangeNotifier {
  FocusController(this.store);
  final AppStore store;

  FocusPhase phase = FocusPhase.idle;
  bool running = false;
  String title = 'Focus session';
  String? taskId;
  String? courseId;
  String? plannedSessionId;
  int workMinutes = 25;
  int breakMinutes = 5;

  DateTime? _endAt;
  Duration _remaining = Duration.zero;
  Timer? _ticker;

  bool get isActive => phase == FocusPhase.work || phase == FocusPhase.rest;

  Duration get remaining {
    if (running && _endAt != null) {
      final r = _endAt!.difference(DateTime.now());
      return r.isNegative ? Duration.zero : r;
    }
    return _remaining;
  }

  Duration get phaseLength =>
      Duration(minutes: phase == FocusPhase.rest ? breakMinutes : workMinutes);

  /// 0.0 → 1.0 progress through the current phase.
  double get progress {
    final total = phaseLength.inSeconds;
    if (total == 0) return 0;
    return (1 - remaining.inSeconds / total).clamp(0.0, 1.0);
  }

  void start({
    required int work,
    required int rest,
    String? title,
    String? taskId,
    String? courseId,
    String? plannedSessionId,
  }) {
    workMinutes = work;
    breakMinutes = rest;
    this.title = (title == null || title.isEmpty) ? 'Focus session' : title;
    this.taskId = taskId;
    this.courseId = courseId;
    this.plannedSessionId = plannedSessionId;
    _begin(FocusPhase.work, Duration(minutes: work));
  }

  void pause() {
    if (!running) return;
    _remaining = remaining;
    running = false;
    _ticker?.cancel();
    notifyListeners();
  }

  void resume() {
    if (running || !isActive) return;
    _begin(phase, _remaining);
  }

  /// Ends the session. Work of 5 minutes or more is still recorded.
  Future<void> stop() async {
    if (phase == FocusPhase.work) {
      final worked = Duration(minutes: workMinutes) - remaining;
      if (worked.inMinutes >= 5) await _record(worked.inMinutes);
    }
    _reset();
  }

  void skipBreak() {
    if (phase == FocusPhase.rest) _finish();
  }

  /// Back to the setup screen after the completion animation.
  void dismiss() => _reset();

  void _begin(FocusPhase p, Duration length) {
    phase = p;
    running = true;
    _endAt = DateTime.now().add(length);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    notifyListeners();
  }

  void _tick() {
    if (remaining > Duration.zero) {
      notifyListeners();
      return;
    }
    if (phase == FocusPhase.work) {
      _record(workMinutes);
      if (breakMinutes > 0) {
        _begin(FocusPhase.rest, Duration(minutes: breakMinutes));
      } else {
        _finish();
      }
    } else {
      _finish();
    }
  }

  void _finish() {
    _ticker?.cancel();
    running = false;
    phase = FocusPhase.finished;
    notifyListeners();
  }

  void _reset() {
    _ticker?.cancel();
    running = false;
    phase = FocusPhase.idle;
    _endAt = null;
    _remaining = Duration.zero;
    notifyListeners();
  }

  Future<void> _record(int minutes) => store.recordFocusSession(
    title: title,
    minutes: minutes,
    courseId: courseId,
    taskId: taskId,
    plannedSessionId: plannedSessionId,
  );

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}
