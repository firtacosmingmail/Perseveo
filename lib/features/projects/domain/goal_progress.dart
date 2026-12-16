/// Progress toward a goal's date, as pure functions over already-synced
/// data (docs/PROJECTS.md "Progress toward the date"): the countdown, the
/// sessions done of the sessions needed before the deadline, and the hours
/// bank. No streaks: nothing here goes down because a day was missed.
library;

import '../../../core/utils/dates.dart';
import '../../focus/models/focus_session.dart';
import '../models/goal.dart';
import '../models/projects_data.dart';
import 'sessions.dart';

// Countdown -------------------------------------------------------------------

/// Calendar days from [today] to [deadline] (0 = due today, negative =
/// passed), or `null` without a deadline. DST-safe ([daysBetween]). The one
/// days-left rule: the Today tab, the goal screen, the widget snapshot and the
/// deadline reminders (3 / 1 / 0 days before) all use it.
int? daysLeftUntil(DateTime? deadline, DateTime today) =>
    deadline == null ? null : daysBetween(dateOnly(today), dateOnly(deadline));

/// "37 days left", "1 day left", "Due today", "The date has passed", or
/// `null` without a deadline. Calm: no "overdue", no alarm.
String? countdownText(DateTime? deadline, DateTime today) {
  final days = daysLeftUntil(deadline, today);
  return days == null ? null : countdownForDays(days);
}

/// The countdown text for [days] left (see [countdownText]). The native
/// widgets use the same four strings (docs/WIDGETS.md "Countdown").
String countdownForDays(int days) {
  if (days > 1) return '$days days left';
  if (days == 1) return '1 day left';
  if (days == 0) return 'Due today';
  return 'The date has passed';
}

// Sessions done / needed ------------------------------------------------------

/// "9 of 24 sessions done".
class SessionProgress {
  /// Sessions in the window that are marked attended.
  final int done;

  /// Sessions planned in the window (after overrides).
  final int needed;

  const SessionProgress({required this.done, required this.needed});

  static const none = SessionProgress(done: 0, needed: 0);

  /// 0…1 for a progress bar (0 when nothing is planned).
  double get fraction => needed == 0 ? 0 : (done / needed).clamp(0, 1);

  /// "9 of 24 sessions done", "1 of 1 session done", or a calm line when
  /// no session is planned before the date.
  String get text => needed == 0
      ? 'No sessions planned before the date'
      : '$done of $needed ${needed == 1 ? 'session' : 'sessions'} done';

  @override
  bool operator ==(Object other) =>
      other is SessionProgress && other.done == done && other.needed == needed;

  @override
  int get hashCode => Object.hash(done, needed);

  @override
  String toString() => 'SessionProgress($done/$needed)';
}

/// The first day that counts for [goal]: the local day it was created.
/// (Each time block also starts no earlier than its own start date.)
DateTime goalWindowStart(Goal goal) => dateOnly(goal.createdAt.toLocal());

/// Sessions done of the sessions needed before [goal]'s deadline.
///
/// **Needed**: every session of the goal's project's time blocks taking
/// place from the day the goal was created ([goalWindowStart]; a block
/// starting later counts from its own start date) to the deadline
/// (inclusive), with the session overrides applied exactly as on the Week
/// tab ([sessionsInRange]): a skipped session is not needed, a moved one
/// counts on the day it now takes place (so moving it past the deadline
/// takes it out, moving one in from after the deadline brings it in), a
/// shrunk one stays. Archived projects are counted too (the caller decides
/// what to show).
///
/// **Done**: those of them marked attended (a focus session that met the
/// attended rule marks it).
///
/// A goal created after its deadline has an empty window. The result never
/// depends on the clock: a missed day changes neither number.
SessionProgress goalSessionProgress(Goal goal, ProjectsData data) {
  final from = goalWindowStart(goal);
  final to = dateOnly(goal.deadline);
  if (to.isBefore(from)) return SessionProgress.none;
  var done = 0, needed = 0;
  for (final block in data.timeBlocksOf(goal.projectId)) {
    for (final s in expandSessions(
      block,
      from: from,
      to: to,
      attended: data.isAttended,
      overrides: data.sessionOverrides.values,
    )) {
      needed++;
      if (s.attended) done++;
    }
  }
  return SessionProgress(done: done, needed: needed);
}

// Hours bank ------------------------------------------------------------------

/// The total time invested toward [goal] (the hours bank) at [now].
///
/// Counted over the goal's project's time blocks, for block sessions whose
/// day (their ORIGINAL day, the identity used by marks and focus sessions)
/// is from the day the goal was created to the deadline, inclusive:
///
/// * each focus session run on it (not deleted, finished, abandoned or still
///   running) adds its focused time, `FocusSession.focusedAt(now)`: elapsed
///   time minus pauses, breaks included, never past its planned end (the
///   same time the attended rule measures);
/// * a session marked attended on which no focus session was run adds its
///   planned length (the block's, or the moved session's new times).
///
/// It is a sum of what was done, so it never decreases when a day is
/// missed or time passes. It goes down only if the user un-marks an
/// attended session or deletes the time block / project / goal.
Duration goalHoursBank(
  Goal goal,
  ProjectsData data,
  Iterable<FocusSession> focusSessions, {
  required DateTime now,
}) {
  final from = goalWindowStart(goal);
  final to = dateOnly(goal.deadline);
  if (to.isBefore(from)) return Duration.zero;
  bool inWindow(DateTime d) => !d.isBefore(from) && !d.isAfter(to);

  final blocks = {for (final b in data.timeBlocksOf(goal.projectId)) b.id: b};
  var total = Duration.zero;
  final focused = <String>{};
  for (final f in focusSessions) {
    if (f.isDeleted || !blocks.containsKey(f.timeBlockId)) continue;
    if (!inWindow(f.date)) continue;
    total += f.focusedAt(now);
    focused.add('${f.timeBlockId}|${dateKey(f.date)}');
  }
  for (final m in data.sessionMarks.values) {
    if (!m.isAttended) continue;
    final block = blocks[m.timeBlockId];
    if (block == null || !inWindow(m.date)) continue;
    if (focused.contains('${m.timeBlockId}|${dateKey(m.date)}')) continue;
    final o = data.sessionOverride(m.timeBlockId, m.date);
    final start = o != null && o.isMoved ? o.startTime! : block.startTime;
    final end = o != null && o.isMoved ? o.endTime! : block.endTime;
    total += Duration(minutes: end.minutesOfDay - start.minutesOfDay);
  }
  return total;
}

/// "31 hours", "2.5 hours", "1 hour", "45 minutes", "0 minutes": the hours
/// bank for display. Under 10 hours with one decimal (rounded down to the
/// tenth, so the number shown never runs ahead of the time banked), then
/// whole hours (rounded down).
String formatHoursBank(Duration d) {
  final minutes = d.isNegative ? 0 : d.inMinutes;
  if (minutes < 60) return minutes == 1 ? '1 minute' : '$minutes minutes';
  if (minutes < 600) {
    final tenths = minutes * 10 ~/ 60;
    final whole = tenths ~/ 10, frac = tenths % 10;
    final n = frac == 0 ? '$whole' : '$whole.$frac';
    return n == '1' ? '1 hour' : '$n hours';
  }
  return '${minutes ~/ 60} hours';
}

/// "31 hours toward Pass the exam".
String hoursBankText(Duration d, String goalTitle) =>
    '${formatHoursBank(d)} toward ${goalTitle.trim()}';

// Together --------------------------------------------------------------------

/// Everything the progress views show for one goal.
class GoalProgress {
  final Goal goal;

  /// [daysLeftUntil] the deadline (negative once passed).
  final int daysLeft;
  final SessionProgress sessions;
  final Duration invested;

  const GoalProgress({
    required this.goal,
    required this.daysLeft,
    required this.sessions,
    required this.invested,
  });

  /// [countdownForDays].
  String get countdown => countdownForDays(daysLeft);

  String get hoursText => hoursBankText(invested, goal.title);
}

/// [GoalProgress] of [goal] at [now].
GoalProgress goalProgress(
  Goal goal,
  ProjectsData data,
  Iterable<FocusSession> focusSessions, {
  required DateTime now,
}) => GoalProgress(
  goal: goal,
  daysLeft: daysLeftUntil(goal.deadline, now)!,
  sessions: goalSessionProgress(goal, data),
  invested: goalHoursBank(goal, data, focusSessions, now: now),
);

/// The goals the Today tab and the widgets count down to: live, not done,
/// in a live, non-archived project, deadline today or later; soonest
/// deadline first (then title, id).
List<Goal> countdownGoals(ProjectsData data, DateTime today) {
  final day = dateOnly(today);
  final out = [
    for (final g in data.goals)
      if (!g.isDeleted &&
          !g.isDone &&
          !(data.project(g.projectId)?.archived ?? true) &&
          !dateOnly(g.deadline).isBefore(day))
        g,
  ];
  out.sort((a, b) {
    final c = a.deadline.compareTo(b.deadline);
    if (c != 0) return c;
    final t = a.title.compareTo(b.title);
    return t != 0 ? t : a.id.compareTo(b.id);
  });
  return out;
}
