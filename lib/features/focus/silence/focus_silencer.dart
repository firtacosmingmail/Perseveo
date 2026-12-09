import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/focus_service.dart';
import 'focus_dnd.dart';

/// Keeps Do Not Disturb in step with the focus timer when "Silence my phone
/// during focus" is on (Android; docs/FOCUS.md "Silence my phone").
///
/// After every [FocusService] event, and once at [start]:
/// * a **running** session (started, resumed, skip break, a synced start)
///   → [FocusDnd.enable] until its `plannedEnd` (the native side also arms
///   an alarm there, so the restore survives the app being killed);
/// * anything else (paused, finished, abandoned, reached its end, no
///   session at app start, the setting turned off) → [FocusDnd.disable].
///
/// Calls are serialised, so fast taps cannot reorder on / off.
class FocusSilencer {
  final FocusService service;
  final FocusDnd dnd;

  /// The "Silence my phone during focus" setting, read on every event.
  final bool Function() enabled;
  final DateTime Function() _now;

  StreamSubscription<Object?>? _events;
  Future<void> _queue = Future.value();

  /// What was last asked of [dnd]: `true` on, `false` off, `null` nothing
  /// yet (the first sync always calls the platform).
  bool? _applied;

  FocusSilencer({
    required this.service,
    required this.dnd,
    required this.enabled,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Listens to the focus events and syncs once now (turning Do Not
  /// Disturb off when no session is running, e.g. after a crash).
  Future<void> start() {
    _events ??= service.events.listen((_) => sync());
    return sync();
  }

  /// Brings Do Not Disturb in line with the active session and the
  /// setting. Call it after the setting changes.
  Future<void> sync() {
    return _queue = _queue.then((_) async {
      try {
        final s = service.active;
        final want =
            enabled() && s != null && s.isRunning && !s.isDueAt(_now());
        if (want) {
          _applied = true;
          await dnd.enable(until: s.plannedEnd);
        } else if (_applied != false) {
          _applied = false;
          await dnd.disable();
        }
      } on Object catch (e) {
        debugPrint('Focus DND: sync failed: $e');
      }
    });
  }

  /// Completes once every queued sync has run (tests).
  @visibleForTesting
  Future<void> get idle => _queue;

  Future<void> dispose() async {
    await _events?.cancel();
    _events = null;
  }
}
