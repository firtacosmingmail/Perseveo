/// The local notifications list (docs/NOTIFICATIONS.md "Notifications
/// list"): what a recorded notification is and what it was about.
library;

import 'dart:convert';

import '../../focus/domain/focus_service.dart'
    show kFocusNotificationId, kFocusPayloadPrefix;
import '../notification_taps.dart';
import '../reminder_check/reminder_check_providers.dart'
    show kReminderTestPayload;
import '../reminder_request.dart';

/// What a notification was about, read from its payload (and id).
enum NotificationKind {
  /// The Projects reminder 15 minutes before a session.
  lead,

  /// The Projects reminder at a session's start.
  start,

  /// A focus timer phase change (break / back to work).
  phase,

  /// The focus timer's "Block done".
  blockDone,

  /// A goal deadline reminder.
  deadline,

  /// A plan task delivery reminder.
  planTask,

  /// A habit reminder.
  habit,

  /// The reminder check's test notification.
  test,

  /// A Projects reminder of an older version (`project:<id>`).
  projectOther,
}

/// The kind of the notification with [payload] and notification [id].
NotificationKind notificationKindOf(String payload, {int? id}) {
  if (payload == kReminderTestPayload) return NotificationKind.test;
  if (payload.startsWith(kFocusPayloadPrefix)) {
    return id == kFocusNotificationId
        ? NotificationKind.blockDone
        : NotificationKind.phase;
  }
  final project = ProjectPayload.parse(payload);
  if (project != null) {
    return switch (project.kind) {
      ProjectReminderKind.lead => NotificationKind.lead,
      ProjectReminderKind.start => NotificationKind.start,
      ProjectReminderKind.deadline => NotificationKind.deadline,
      ProjectReminderKind.planTask => NotificationKind.planTask,
      null when project.isSessionStart => NotificationKind.start,
      null => NotificationKind.projectOther,
    };
  }
  return NotificationKind.habit;
}

/// A notification the app scheduled and that has not fired yet (the
/// "ledger"): what the OS should show at [fireAt]. Kept so the app knows,
/// at the next open, what fired (or should have) while it was closed.
class ScheduledNotification {
  final int id;
  final String payload;
  final String title;
  final String body;
  final ReminderRepeat repeat;

  /// The (next) fire time, local.
  final DateTime fireAt;

  const ScheduledNotification({
    required this.id,
    required this.payload,
    required this.title,
    required this.body,
    required this.repeat,
    required this.fireAt,
  });

  factory ScheduledNotification.of(ReminderRequest r) => ScheduledNotification(
    id: r.id,
    payload: r.habitId,
    title: r.title,
    body: r.body,
    repeat: r.repeat,
    fireAt: r.firstFire,
  );

  ScheduledNotification at(DateTime next) => ScheduledNotification(
    id: id,
    payload: payload,
    title: title,
    body: body,
    repeat: repeat,
    fireAt: next,
  );

  String encode() => jsonEncode({
    'id': id,
    'payload': payload,
    'title': title,
    'body': body,
    'repeat': repeat.name,
    'at': fireAt.millisecondsSinceEpoch,
  });

  static ScheduledNotification? decode(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return ScheduledNotification(
        id: (j['id'] as num).toInt(),
        payload: j['payload'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        repeat: ReminderRepeat.values.byName(j['repeat'] as String),
        fireAt: DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()),
      );
    } on Object {
      return null;
    }
  }

  @override
  String toString() => 'ScheduledNotification(#$id $payload @ $fireAt)';
}

/// One row of the notifications list: a notification that fired (or should
/// have) at [firedAt].
class NotificationEntry {
  /// The notification id (see `reminder_ids.dart`, Projects and focus ids).
  final int notificationId;
  final String payload;
  final String title;
  final String body;
  final DateTime firedAt;

  /// Seen in the list (or opened).
  final bool read;

  const NotificationEntry({
    required this.notificationId,
    required this.payload,
    required this.title,
    required this.body,
    required this.firedAt,
    this.read = false,
  });

  /// Unique per occurrence: the same daily reminder fires once a day.
  String get key => '$notificationId@${firedAt.millisecondsSinceEpoch}';

  NotificationKind get kind => notificationKindOf(payload, id: notificationId);

  /// The project of a Projects notification, else `null`.
  String? get projectId {
    final id = ProjectPayload.parse(payload)?.projectId;
    return id == null || id.isEmpty ? null : id;
  }

  NotificationEntry copyWith({bool? read}) => NotificationEntry(
    notificationId: notificationId,
    payload: payload,
    title: title,
    body: body,
    firedAt: firedAt,
    read: read ?? this.read,
  );

  /// The tap this entry stands for (same routing and analytics as a tap on
  /// the notification itself).
  NotificationTap toTap() =>
      NotificationTap(payload: payload, id: notificationId);

  String encode() => jsonEncode({
    'id': notificationId,
    'payload': payload,
    'title': title,
    'body': body,
    'at': firedAt.millisecondsSinceEpoch,
    'read': read,
  });

  static NotificationEntry? decode(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return NotificationEntry(
        notificationId: (j['id'] as num).toInt(),
        payload: j['payload'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        firedAt: DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()),
        read: j['read'] as bool? ?? false,
      );
    } on Object {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationEntry &&
      other.notificationId == notificationId &&
      other.payload == payload &&
      other.title == title &&
      other.body == body &&
      other.firedAt == firedAt &&
      other.read == read;

  @override
  int get hashCode =>
      Object.hash(notificationId, payload, title, body, firedAt, read);

  @override
  String toString() =>
      'NotificationEntry(#$notificationId $payload @ $firedAt'
      '${read ? ', read' : ''})';
}
