/// Analytics the home-screen widgets cannot send themselves.
///
/// A widget has no PostHog SDK and no consent state, so the native Pomodoro
/// widget appends what happened to a small list in the shared widget storage
/// (`WidgetConstants.widgetEventsKey`) and the app sends it through the
/// normal [Analytics] interface (consent included) on its next start or
/// resume. A locked widget's tap opens the app, so `widget_locked_tap` is
/// sent at once by the Plus screen instead (docs/ANALYTICS.md).
library;

import 'dart:convert';
import 'dart:developer' as developer;

import '../../core/analytics/analytics.dart';
import '../../core/analytics/analytics_events.dart';
import '../widgets_bridge/widget_constants.dart';
import '../widgets_bridge/widget_store.dart';
import 'pomodoro_timer.dart';

/// Event types the native widgets write.
abstract final class WidgetEventTypes {
  static const pomodoroStarted = 'pomodoro_started';
  static const pomodoroFinished = 'pomodoro_finished';
}

/// At most this many queued events are sent per drain (a widget pressed
/// many times while the app never ran must not flood analytics).
const maxWidgetEventsPerDrain = 50;

/// Sends the queued widget events and clears the queue, then records a
/// Pomodoro that ended without anyone noticing (iOS has no code running at
/// the end; the Android alarm may have been delayed) as finished, once.
/// Returns the number of events sent. Never throws.
Future<int> drainWidgetEvents(
  WidgetStore store,
  Analytics analytics, {
  required DateTime now,
}) async {
  var sent = 0;
  try {
    final raw = await store.read(WidgetConstants.widgetEventsKey);
    if (raw != null && raw.isNotEmpty) {
      // Clear first: a widget event appended meanwhile is rare, and losing
      // one analytics event beats sending a list twice.
      await store.write(WidgetConstants.widgetEventsKey, null);
      final list = jsonDecode(raw);
      if (list is List) {
        for (final e in list.take(maxWidgetEventsPerDrain)) {
          if (e is! Map) continue;
          switch (e['type']) {
            case WidgetEventTypes.pomodoroStarted:
              final minutes = e['minutes'];
              if (minutes is num) {
                analytics.pomodoroWidgetStarted(minutes: minutes.toInt());
                sent++;
              }
            case WidgetEventTypes.pomodoroFinished:
              analytics.pomodoroWidgetFinished();
              sent++;
          }
        }
      }
    }
  } on Object catch (e) {
    developer.log('Widget events not sent: $e', name: 'WidgetBridge');
  }
  try {
    final timer = PomodoroTimer.tryDecode(
      await store.read(WidgetConstants.pomodoroKey),
    );
    if (timer != null &&
        !timer.finishedRecorded &&
        timer.statusAt(now) == PomodoroStatus.done) {
      await store.write(
        WidgetConstants.pomodoroKey,
        timer.copyWith(finishedRecorded: true).encode(),
      );
      analytics.pomodoroWidgetFinished();
      sent++;
    }
  } on Object catch (e) {
    developer.log('Pomodoro state not read: $e', name: 'WidgetBridge');
  }
  return sent;
}
