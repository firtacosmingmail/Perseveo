/// Pure rules of the missed-notifications handling (docs/NOTIFICATIONS.md
/// "Missed notifications"):
///
/// * never hand the OS a fire time that has passed ([futureRequests]);
/// * per kind, whether the reason a notification was sent is still active
///   ([isNotificationRelevant]);
/// * on app open, at most ONE missed notification is shown again: the most
///   recent one still relevant ([pickMissedBanner]).
library;

import '../../../core/utils/dates.dart';
import '../../../data/models/habit.dart';
import '../../focus/domain/focus_service.dart' show kFocusPayloadPrefix;
import '../../focus/models/focus_session.dart';
import '../../projects/domain/sessions.dart';
import '../../projects/models/projects_data.dart';
import '../notification_taps.dart';
import '../reminder_request.dart';
import 'notification_entry.dart';

/// Keep at most this many entries in the list…
const kNotificationListMaxItems = 100;

/// …and none older than this.
const kNotificationListMaxAge = Duration(days: 14);

/// Platforms schedule to the second (the mobile scheduler drops the
/// milliseconds), so compare there.
DateTime _toSecond(DateTime t) => t.subtract(
  Duration(milliseconds: t.millisecond, microseconds: t.microsecond),
);

/// [requests] with no fire time at or before [now]: Android and iOS show a
/// notification scheduled in the past at once, which is how missed
/// reminders came back in a burst. A one-shot whose time has passed is
/// dropped (the notifications list records it instead); a daily / weekly
/// repeat is moved to its next occurrence after [now].
List<ReminderRequest> futureRequests(
  List<ReminderRequest> requests, {
  required DateTime now,
}) {
  final out = <ReminderRequest>[];
  for (final r in requests) {
    if (_toSecond(r.firstFire).isAfter(now)) {
      out.add(r);
      continue;
    }
    if (r.repeat == ReminderRepeat.once) continue;
    final next = nextOccurrenceAfter(r.firstFire, r.repeat, now);
    out.add(
      ReminderRequest(
        id: r.id,
        habitId: r.habitId,
        slot: r.slot,
        title: r.title,
        body: r.body,
        repeat: r.repeat,
        firstFire: next,
        category: r.category,
      ),
    );
  }
  return out;
}

int _periodDays(ReminderRepeat repeat) => switch (repeat) {
  ReminderRepeat.daily => 1,
  ReminderRepeat.weekly => 7,
  ReminderRepeat.once => 0,
};

DateTime _shift(DateTime t, int days) =>
    DateTime(t.year, t.month, t.day + days, t.hour, t.minute, t.second);

/// The last occurrence of a repeat first firing at [first] that is at or
/// before [now] (calendar days, DST-safe), or `null` when [first] is after
/// [now]. A one-shot's only occurrence is [first].
DateTime? lastOccurrenceAtOrBefore(
  DateTime first,
  ReminderRepeat repeat,
  DateTime now,
) {
  if (_toSecond(first).isAfter(now)) return null;
  final period = _periodDays(repeat);
  if (period == 0) return first;
  final days = daysBetween(dateOnly(first), dateOnly(now));
  var k = days - days % period;
  var t = _shift(first, k);
  if (_toSecond(t).isAfter(now)) {
    k -= period;
    t = _shift(first, k);
  }
  return t;
}

/// The first occurrence of a daily / weekly repeat strictly after [now].
DateTime nextOccurrenceAfter(
  DateTime first,
  ReminderRepeat repeat,
  DateTime now,
) {
  final period = _periodDays(repeat);
  assert(period > 0, 'one-shots have no next occurrence');
  final last = lastOccurrenceAtOrBefore(first, repeat, now);
  return last == null ? first : _shift(last, period);
}

/// What the relevance rules look at, read when they run.
class RelevanceContext {
  final DateTime now;
  final ProjectsData data;

  /// The active (running or paused) focus session, if any.
  final FocusSession? activeFocus;
  final Habit? Function(String habitId) habit;

  /// Whether the habit is checked in on that day.
  final bool Function(String habitId, DateTime day) checkedIn;

  const RelevanceContext({
    required this.now,
    required this.data,
    required this.habit,
    required this.checkedIn,
    this.activeFocus,
  });
}

/// Lead / start reminder: relevant while that session has not ended, and is
/// not skipped, moved (the new time gets its own reminder) or attended. Its
/// project must still be there and not archived.
bool isSessionReminderRelevant(ProjectPayload p, RelevanceContext c) {
  final blockId = p.timeBlockId;
  final date = p.date;
  if (blockId == null || date == null) return false;
  final project = c.data.project(p.projectId);
  if (project == null || project.archived) return false;
  final block = c.data.timeBlock(blockId);
  if (block == null || !hasSessionOn(block, date: date)) return false;
  final override = c.data.sessionOverride(blockId, date);
  if (override != null && (override.isSkipped || override.isMoved)) {
    return false;
  }
  if (c.data.isAttended(blockId, date)) return false;
  // A shrunk session keeps its place and times (only its focus is shorter).
  var end = block.endTime.on(date);
  // A block that ends after midnight.
  if (!end.isAfter(block.startTime.on(date))) end = addDays(end, 1);
  return c.now.isBefore(end);
}

/// Focus phase change and "Block done": only while that focus session is
/// still active. "Block done" fires when the session ends, so once it has
/// ended it is list-only.
bool isFocusNotificationRelevant(String sessionId, RelevanceContext c) {
  final active = c.activeFocus;
  return active != null && active.isActive && active.id == sessionId;
}

/// Goal deadline reminder: relevant until the deadline day is over, unless
/// the goal is done (or gone, or its project archived). The payload names
/// the project and the deadline, so any not-done goal of that project with
/// that deadline counts.
bool isDeadlineReminderRelevant(ProjectPayload p, RelevanceContext c) {
  final deadline = p.date;
  if (deadline == null) return false;
  if (dateOnly(c.now).isAfter(dateOnly(deadline))) return false;
  final project = c.data.project(p.projectId);
  if (project == null || project.archived) return false;
  return c.data
      .goalsOf(p.projectId)
      .any((g) => !g.isDone && isSameDay(g.deadline, deadline));
}

/// Plan task delivery reminder: relevant until the task is done or its
/// delivery date has passed (any not-done task of the project's not-done
/// goals with that delivery date counts).
bool isPlanTaskReminderRelevant(ProjectPayload p, RelevanceContext c) {
  final delivery = p.date;
  if (delivery == null) return false;
  if (dateOnly(c.now).isAfter(dateOnly(delivery))) return false;
  final project = c.data.project(p.projectId);
  if (project == null || project.archived) return false;
  for (final goal in c.data.goalsOf(p.projectId)) {
    if (goal.isDone) continue;
    for (final t in c.data.planTasksOf(goal.id)) {
      final d = t.deliveryDate;
      if (!t.done && d != null && isSameDay(d, delivery)) return true;
    }
  }
  return false;
}

/// Habit reminder: relevant until the end of the day it fired, unless the
/// habit was checked in that day (or archived / deleted).
bool isHabitReminderRelevant(
  String habitId,
  DateTime firedAt,
  RelevanceContext c,
) {
  if (!isSameDay(firedAt, c.now)) return false;
  final habit = c.habit(habitId);
  if (habit == null || habit.archived) return false;
  return !c.checkedIn(habitId, dateOnly(firedAt));
}

/// Whether the reason [e] was sent is still active (one rule per kind; the
/// test notification and old-format Projects reminders never are).
bool isNotificationRelevant(NotificationEntry e, RelevanceContext c) {
  if (e.firedAt.isAfter(c.now)) return false;
  switch (e.kind) {
    case NotificationKind.lead:
    case NotificationKind.start:
      final p = ProjectPayload.parse(e.payload);
      return p != null && isSessionReminderRelevant(p, c);
    case NotificationKind.phase:
    case NotificationKind.blockDone:
      return isFocusNotificationRelevant(
        e.payload.substring(kFocusPayloadPrefix.length),
        c,
      );
    case NotificationKind.deadline:
      final p = ProjectPayload.parse(e.payload);
      return p != null && isDeadlineReminderRelevant(p, c);
    case NotificationKind.planTask:
      final p = ProjectPayload.parse(e.payload);
      return p != null && isPlanTaskReminderRelevant(p, c);
    case NotificationKind.habit:
      return isHabitReminderRelevant(e.payload, e.firedAt, c);
    case NotificationKind.test:
    case NotificationKind.projectOther:
      return false;
  }
}

/// The one missed notification to show again on app open: the most recent
/// of [missed] that is still [relevant], or `null`. Never more than one.
NotificationEntry? pickMissedBanner(
  Iterable<NotificationEntry> missed,
  bool Function(NotificationEntry) relevant,
) {
  NotificationEntry? best;
  for (final e in missed) {
    if (e.read || !relevant(e)) continue;
    if (best == null ||
        e.firedAt.isAfter(best.firedAt) ||
        (e.firedAt == best.firedAt && e.notificationId > best.notificationId)) {
      best = e;
    }
  }
  return best;
}

/// [entries] newest first, without those older than [maxAge] before [now],
/// at most [maxItems].
List<NotificationEntry> prunedEntries(
  Iterable<NotificationEntry> entries, {
  required DateTime now,
  int maxItems = kNotificationListMaxItems,
  Duration maxAge = kNotificationListMaxAge,
}) {
  final cutoff = now.subtract(maxAge);
  final sorted = entries.where((e) => !e.firedAt.isBefore(cutoff)).toList()
    ..sort((a, b) {
      final c = b.firedAt.compareTo(a.firedAt);
      return c != 0 ? c : b.notificationId.compareTo(a.notificationId);
    });
  return sorted.length > maxItems ? sorted.sublist(0, maxItems) : sorted;
}
