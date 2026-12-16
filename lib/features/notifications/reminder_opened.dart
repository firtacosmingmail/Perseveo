/// The `reminder_opened` analytics event (docs/ANALYTICS.md): every
/// notification tap or action seen by `NotificationTapHub`, the one that
/// launched the app included.
library;

import 'dart:async';

import '../../core/analytics/analytics.dart';
import '../../core/analytics/analytics_events.dart';
import '../focus/domain/focus_service.dart'
    show kFocusNotificationId, kFocusPayloadPrefix;
import 'notification_taps.dart';
import 'reminder_check/reminder_check_providers.dart' show kReminderTestPayload;

/// The event's properties for [tap] at [now], or `null` for a tap without
/// a payload. No ids, titles or dates leave this function.
({
  ReminderOpenedKind kind,
  ReminderOpenedAction action,
  int? minutesFromBlockStart,
})?
reminderOpenedOf(NotificationTap tap, {required DateTime now}) {
  final payload = tap.payload;
  if (payload == null || payload.isEmpty) return null;
  final action = tap.actionId == kStartFocusActionId
      ? ReminderOpenedAction.startFocus
      : ReminderOpenedAction.tap;
  int? minutes;
  final ReminderOpenedKind kind;
  if (payload == kReminderTestPayload) {
    kind = ReminderOpenedKind.test;
  } else if (payload.startsWith(kFocusPayloadPrefix)) {
    kind = tap.id == kFocusNotificationId
        ? ReminderOpenedKind.blockDone
        : ReminderOpenedKind.phase;
  } else if (ProjectPayload.parse(payload) case final project?) {
    kind = switch (project.kind) {
      ProjectReminderKind.lead => ReminderOpenedKind.lead,
      ProjectReminderKind.start => ReminderOpenedKind.start,
      ProjectReminderKind.deadline => ReminderOpenedKind.deadline,
      ProjectReminderKind.planTask => ReminderOpenedKind.planTask,
      null when project.isSessionStart => ReminderOpenedKind.start,
      null => ReminderOpenedKind.projectUnknown,
    };
    final start = project.blockStart;
    if (start != null) minutes = roundedMinutes(now.difference(start));
  } else {
    kind = ReminderOpenedKind.habit;
  }
  return (kind: kind, action: action, minutesFromBlockStart: minutes);
}

/// Sends `reminder_opened` for each tap, through [Analytics] (so consent
/// and opt-out apply as for every event):
///
/// * the cold-start launch tap counts once per app run, even if the
///   scheduler reports it again or the same response also arrives as a
///   regular tap;
/// * a tap that arrives before analytics is switched on (the launch tap
///   comes before the stored consent / UMP verdict is applied) is kept
///   while [mayEnableSoon] says consent may still turn sending on, and
///   sent once it does; it is dropped when consent ends up off or after
///   [holdFor].
class ReminderOpenedTracker {
  final Analytics Function() analytics;
  final String Function() platform;
  final DateTime Function() now;

  /// Whether consent may still switch sending on (undecided, or decided
  /// "on" but not applied yet).
  final bool Function() mayEnableSoon;
  final Duration retryEvery;
  final Duration holdFor;

  ReminderOpenedTracker({
    required this.analytics,
    required this.platform,
    required this.now,
    required this.mayEnableSoon,
    this.retryEvery = const Duration(seconds: 1),
    this.holdFor = const Duration(minutes: 2),
  });

  bool _launchCounted = false;
  NotificationTap? _launchTap;
  DateTime? _launchAt;
  final List<void Function(Analytics)> _held = [];
  Timer? _retry;
  DateTime? _holdUntil;

  void onTap(NotificationTap tap) {
    final at = now();
    if (tap.launch) {
      if (_launchCounted) return;
      _launchCounted = true;
      _launchTap = tap;
      _launchAt = at;
    } else if (_isLaunchEcho(tap, at)) {
      return;
    }
    final props = reminderOpenedOf(tap, now: at);
    if (props == null) return;
    final os = platform();
    void send(Analytics a) => a.reminderOpened(
      props.kind,
      action: props.action,
      platform: os,
      minutesFromBlockStart: props.minutesFromBlockStart,
    );
    final a = analytics();
    if (a.enabled) {
      send(a);
    } else if (mayEnableSoon() && _held.length < 4) {
      _held.add(send);
      _holdUntil = at.add(holdFor);
      _retry ??= Timer.periodic(retryEvery, (_) => _flush());
    }
  }

  /// The launch response delivered again as a plain tap right after.
  bool _isLaunchEcho(NotificationTap tap, DateTime at) {
    final launch = _launchTap;
    final launchAt = _launchAt;
    if (launch == null || launchAt == null) return false;
    return tap.payload == launch.payload &&
        tap.actionId == launch.actionId &&
        tap.id == launch.id &&
        at.difference(launchAt) < const Duration(seconds: 10);
  }

  void _flush() {
    final a = analytics();
    if (a.enabled) {
      for (final send in _held) {
        send(a);
      }
      _stop();
    } else if (!mayEnableSoon() || !now().isBefore(_holdUntil!)) {
      _stop();
    }
  }

  void _stop() {
    _held.clear();
    _retry?.cancel();
    _retry = null;
  }

  void dispose() => _stop();
}
