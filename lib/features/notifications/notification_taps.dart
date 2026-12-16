/// Notification taps and actions → in-app location. The one place that
/// reads notification payloads (habit, Projects and focus notifications).
library;

import '../../core/router/app_routes.dart';
import '../../core/utils/dates.dart';
import '../focus/domain/focus_service.dart' show kFocusPayloadPrefix;

/// Payload prefix of the Projects notifications (`project:<projectId>`, or
/// `project:<projectId>|<timeBlockId>|<yyyy-MM-dd>` for a session start
/// reminder with the focus timer on).
const kProjectPayloadPrefix = 'project:';

/// Separator of the parts of a session start payload.
const kPayloadSeparator = '|';

/// The "Start focus" action of a session start reminder (Android action id
/// and iOS action identifier).
const kStartFocusActionId = 'start_focus';
const kStartFocusActionTitle = 'Start focus';

/// The iOS notification category that carries [kStartFocusActionId]; also
/// marks a [ReminderRequest] that should show the action on Android.
const kStartFocusCategory = 'session_start';

/// A session start payload: `project:<projectId>|<timeBlockId>|<date>`,
/// plus `|k=start|s=<epoch minutes>` when the session's [start] is given.
String sessionStartPayload(
  String projectId,
  String timeBlockId,
  DateTime date, {
  DateTime? start,
}) => ProjectPayload(
  projectId: projectId,
  timeBlockId: timeBlockId,
  date: date,
  kind: start == null ? null : ProjectReminderKind.start,
  blockStart: start,
).encode();

/// What a Projects notification is about (the `k=` part of its payload).
enum ProjectReminderKind {
  /// The reminder 15 minutes before a session (`k=lead`).
  lead('lead'),

  /// The reminder at a session's start (`k=start`).
  start('start'),

  /// A goal deadline reminder (`k=deadline`).
  deadline('deadline'),

  /// A plan task delivery reminder (`k=plan_task`).
  planTask('plan_task');

  final String code;
  const ProjectReminderKind(this.code);

  static ProjectReminderKind? fromCode(String code) {
    for (final k in values) {
      if (k.code == code) return k;
    }
    return null;
  }
}

/// The payload of a Projects notification, parsed and written in one place:
///
/// ```text
/// project:<projectId>[|<timeBlockId>|<yyyy-MM-dd>[|k=<kind>][|s=<start>]]
/// ```
///
/// (`s=`: the session start, in minutes since the epoch.)
///
/// * `project:p1|b1|2026-01-05|k=lead|s=29440000`: a lead reminder;
/// * `project:p1|b1|2026-01-05|k=start|s=…`: a session start;
/// * `project:p1||2026-02-01|k=deadline`, `project:p1||…|k=plan_task`.
///
/// Older app versions scheduled `project:<id>` (any Projects reminder;
/// [kind] `null`, [isLegacy]) and `project:<id>|<block>|<date>` (a session
/// start without `k=`); both still parse. Unknown `key=value` parts are
/// ignored, so the format can grow.
class ProjectPayload {
  final String projectId;
  final String? timeBlockId;

  /// The session's date (its original date when moved), the deadline or
  /// the delivery date.
  final DateTime? date;
  final ProjectReminderKind? kind;

  /// When the session starts (lead and start reminders).
  final DateTime? blockStart;

  /// Parsed from the old one-part form `project:<id>`.
  final bool isLegacy;

  const ProjectPayload({
    required this.projectId,
    this.timeBlockId,
    this.date,
    this.kind,
    this.blockStart,
    this.isLegacy = false,
  });

  String encode() {
    final parts = [projectId];
    final d = date;
    if (timeBlockId != null || d != null || kind != null) {
      parts
        ..add(timeBlockId ?? '')
        ..add(d == null ? '' : dateKey(d));
    }
    final k = kind;
    if (k != null) parts.add('k=${k.code}');
    final s = blockStart;
    if (s != null) {
      parts.add(
        's=${s.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute}',
      );
    }
    return '$kProjectPayloadPrefix${parts.join(kPayloadSeparator)}';
  }

  /// `null` for anything that is not a Projects payload.
  static ProjectPayload? parse(String? payload) {
    if (payload == null || !payload.startsWith(kProjectPayloadPrefix)) {
      return null;
    }
    final parts = payload
        .substring(kProjectPayloadPrefix.length)
        .split(kPayloadSeparator);
    final projectId = parts.first;
    if (parts.length == 1) {
      return ProjectPayload(projectId: projectId, isLegacy: true);
    }
    final block = parts[1];
    final date = parts.length > 2 ? _strictDate(parts[2]) : null;
    ProjectReminderKind? kind;
    DateTime? start;
    for (final part in parts.skip(3)) {
      if (part.startsWith('k=')) {
        kind = ProjectReminderKind.fromCode(part.substring(2));
      } else if (part.startsWith('s=')) {
        final minutes = int.tryParse(part.substring(2));
        if (minutes != null) {
          start = DateTime.fromMillisecondsSinceEpoch(
            minutes * Duration.millisecondsPerMinute,
          );
        }
      }
    }
    return ProjectPayload(
      projectId: projectId,
      timeBlockId: block.isEmpty ? null : block,
      date: date,
      kind: kind,
      blockStart: start,
    );
  }

  /// A session start reminder: `k=start`, or the old three-part form.
  bool get isSessionStart =>
      kind == ProjectReminderKind.start ||
      (kind == null && !isLegacy && timeBlockId != null && date != null);
}

/// A tap on a notification (plain tap: [actionId] is `null`), or on one of
/// its actions.
class NotificationTap {
  final String? payload;
  final String? actionId;

  /// The notification id, when the platform reports it.
  final int? id;

  /// The tap that launched the app from a cold start
  /// (`getNotificationAppLaunchDetails`).
  final bool launch;

  const NotificationTap({
    this.payload,
    this.actionId,
    this.id,
    this.launch = false,
  });

  @override
  bool operator ==(Object other) =>
      other is NotificationTap &&
      other.payload == payload &&
      other.actionId == actionId &&
      other.id == id &&
      other.launch == launch;

  @override
  int get hashCode => Object.hash(payload, actionId, id, launch);

  @override
  String toString() =>
      'NotificationTap($payload, action: $actionId, id: $id'
      '${launch ? ', launch' : ''})';
}

/// Where a [tap] leads, or `null` to just open the app where it was.
///
/// Behind `FeatureFlags.focusTimer` ([focusTimer]): with the flag off every
/// tap keeps today's behaviour (the app opens, no navigation).
///
/// * `focus:<sessionId>` → `/focus`.
/// * A session start reminder ([ProjectPayload.isSessionStart]), plain tap
///   or "Start focus" → `/focus/start?block=…&date=…`.
/// * Any other Projects notification (the 15-minute lead reminder,
///   deadlines, plan tasks, the old `project:<projectId>`) → the project.
/// * Anything else (a habit id) → `null`.
String? notificationTapLocation(
  NotificationTap tap, {
  required bool focusTimer,
}) {
  if (!focusTimer) return null;
  final payload = tap.payload;
  if (payload == null || payload.isEmpty) return null;
  if (payload.startsWith(kFocusPayloadPrefix)) return AppRoutes.focus;
  final project = ProjectPayload.parse(payload);
  if (project == null) return null;
  final blockId = project.timeBlockId;
  final date = project.date;
  if (project.isSessionStart && blockId != null && date != null) {
    return AppRoutes.focusStart(blockId, dateKey(date));
  }
  if (project.projectId.isEmpty) return null;
  return AppRoutes.projectDetails(Uri.encodeComponent(project.projectId));
}

DateTime? _strictDate(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
  final d = parseDateKey(value);
  return dateKey(d) == value ? d : null;
}

/// Hands the taps from the platform scheduler to whoever routes them
/// (`NotificationsBootstrap`). Taps that arrive before a listener is set
/// (the tap that launched the app) are kept and delivered on [listen].
class NotificationTapHub {
  final List<NotificationTap> _pending = [];
  void Function(NotificationTap)? _listener;

  /// Sees every tap as it arrives, listener or not (the reminder check
  /// counts a tapped reminder as delivered).
  final void Function(NotificationTap)? observer;

  NotificationTapHub({this.observer});

  void add(NotificationTap tap) {
    observer?.call(tap);
    final listener = _listener;
    if (listener == null) {
      // Bounded: with the focus timer off nobody listens.
      if (_pending.length >= 4) _pending.removeAt(0);
      _pending.add(tap);
    } else {
      listener(tap);
    }
  }

  /// Sets the (single) listener and delivers the taps kept so far.
  void listen(void Function(NotificationTap) listener) {
    _listener = listener;
    final kept = List.of(_pending);
    _pending.clear();
    kept.forEach(listener);
  }

  void cancel() => _listener = null;
}
