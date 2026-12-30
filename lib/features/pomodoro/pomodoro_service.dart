/// Reads and stops the Pomodoro widget's timer from the app (the in-app
/// view `/pomodoro`, docs/WIDGETS.md "Pomodoro widget"). The timer is
/// started only on the widget; the app never starts one and never creates
/// a time-block focus session for it.
library;

import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/analytics/analytics_events.dart';
import '../../core/analytics/analytics_providers.dart';
import '../../domain/providers.dart';
import '../widgets_bridge/widget_bridge.dart';
import '../widgets_bridge/widget_constants.dart';
import '../widgets_bridge/widget_store.dart';
import 'pomodoro_timer.dart';

/// The MethodChannel of the native side: Android (`MainActivity`) cancels
/// the "Pomodoro done" alarm, iOS (`AppDelegate`) removes the pending
/// notification.
const kPomodoroChannel = 'ro.csm.perseveo/pomodoro';

/// The native "Pomodoro done" reminder.
abstract interface class PomodoroNative {
  /// Cancels the pending "Pomodoro done" notification / alarm.
  Future<void> cancelDoneReminder();
}

class MethodChannelPomodoroNative implements PomodoroNative {
  const MethodChannelPomodoroNative();

  static const _channel = MethodChannel(kPomodoroChannel);

  @override
  Future<void> cancelDoneReminder() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('cancel');
    } on Object catch (e) {
      // No channel (desktop, tests) or an old build: the alarm receiver /
      // notification is harmless (Android checks the state first).
      developer.log('Pomodoro reminder not cancelled: $e', name: 'Pomodoro');
    }
  }
}

final pomodoroNativeProvider = Provider<PomodoroNative>(
  (ref) => const MethodChannelPomodoroNative(),
);

/// The app side of the Pomodoro widget's shared state.
class PomodoroService {
  final WidgetStore? _store;
  final PomodoroNative _native;
  final Analytics _analytics;
  final DateTime Function() _clock;

  PomodoroService(this._store, this._native, this._analytics, this._clock);

  /// Whether this platform has the shared widget storage (not web/desktop).
  bool get isAvailable => _store != null;

  /// The stored timer, or `null` when idle (or no widget storage).
  Future<PomodoroTimer?> read() async {
    final store = _store;
    if (store == null) return null;
    try {
      return PomodoroTimer.tryDecode(
        await store.read(WidgetConstants.pomodoroKey),
      );
    } on Object catch (e) {
      developer.log('Pomodoro state not read: $e', name: 'Pomodoro');
      return null;
    }
  }

  /// Stop (while running) or Reset (when done): clears the shared state,
  /// cancels the "Pomodoro done" reminder and redraws the widget. A done
  /// timer not yet counted is counted as finished first.
  Future<void> stop() async {
    final store = _store;
    if (store == null) return;
    final timer = await read();
    if (timer != null &&
        !timer.finishedRecorded &&
        timer.statusAt(_clock()) == PomodoroStatus.done) {
      _analytics.pomodoroWidgetFinished();
    }
    await store.write(WidgetConstants.pomodoroKey, null);
    await _native.cancelDoneReminder();
    await store.refreshPomodoroWidget();
  }

  /// The in-app view saw the timer reach its end: count it once.
  Future<void> markFinished(PomodoroTimer timer) async {
    final store = _store;
    if (store == null || timer.finishedRecorded) return;
    final current = await read();
    // Stopped or restarted on the widget meanwhile.
    if (current == null ||
        current.startedAtMs != timer.startedAtMs ||
        current.finishedRecorded) {
      return;
    }
    await store.write(
      WidgetConstants.pomodoroKey,
      current.copyWith(finishedRecorded: true).encode(),
    );
    _analytics.pomodoroWidgetFinished();
  }
}

final pomodoroServiceProvider = Provider<PomodoroService>(
  (ref) => PomodoroService(
    ref.watch(widgetStoreProvider),
    ref.watch(pomodoroNativeProvider),
    ref.watch(analyticsProvider),
    () => ref.read(clockProvider)(),
  ),
);
