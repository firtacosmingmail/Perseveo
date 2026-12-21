/// What the Today tab shows, as pure functions over the local data (the
/// clock is a parameter): the session now and the next one, overlapping
/// sessions, the tasks due and the habits of the active goals.
library;

import '../../core/utils/dates.dart';
import '../../data/models/habit.dart';
import '../projects/domain/overlap.dart';
import '../projects/domain/sessions.dart';
import '../projects/models/goal.dart';
import '../projects/models/plan_task.dart';
import '../projects/models/project.dart';
import '../projects/models/projects_data.dart';
import '../projects/models/session.dart';

/// How many days ahead (after today) the next block is looked for.
const todayNextBlockLookAheadDays = 7;

/// The next block session to work on: the first session of a non-archived
/// project from today to [todayNextBlockLookAheadDays] days ahead whose end
/// is after [now], not attended and not already focused on
/// ([hasFocusSession]). A session in progress counts (its end is ahead).
/// `null` when there is none.
Session? nextBlockSession(
  ProjectsData data, {
  required DateTime now,
  bool Function(String timeBlockId, DateTime date)? hasFocusSession,
}) {
  final today = dateOnly(now);
  final sessions = sessionsInRange(
    data,
    from: today,
    to: addDays(today, todayNextBlockLookAheadDays),
    includeArchivedProjects: false,
  );
  for (final s in sessions) {
    if (!s.end.isAfter(now) || s.attended) continue;
    if (data.project(s.projectId) == null) continue;
    if (hasFocusSession?.call(s.timeBlockId, s.originalDate) ?? false) {
      continue;
    }
    return s;
  }
  return null;
}

/// Today's sessions of the live, non-archived projects (moves and skips
/// applied), in [compareSessions] order.
List<Session> _todaySessions(ProjectsData data, DateTime now) {
  final today = dateOnly(now);
  return [
    for (final s in sessionsInRange(
      data,
      from: today,
      to: today,
      includeArchivedProjects: false,
    ))
      if (data.project(s.projectId) != null) s,
  ];
}

/// What the Today tab shows in "What to do now" and "Next block".
class NowAndNext {
  /// The session taking place now ([isSessionNow]), or `null`.
  final Session? current;

  /// The session after [current] today (or the next one today when nothing
  /// is running), or `null` when nothing else is scheduled today.
  final Session? next;

  const NowAndNext({this.current, this.next});
}

/// The session taking place at [now] and the next one today, with the
/// session overrides (moves, skips) applied, archived projects left out.
///
/// * current: a session whose window contains [now]. When several overlap,
///   the one the running focus timer is on ([focusKey], a `Session.key`),
///   else the earliest ([compareSessions]).
/// * next: the first session today that starts after [now] and is not
///   attended nor already focused on ([hasFocusSession]). Sessions running
///   alongside [current] (overlaps) are not "next".
NowAndNext nowAndNextSessions(
  ProjectsData data, {
  required DateTime now,
  bool Function(String timeBlockId, DateTime date)? hasFocusSession,
  String? focusKey,
}) {
  final sessions = _todaySessions(data, now);
  final running = [
    for (final s in sessions)
      if (isSessionNow(s, now)) s,
  ];
  final current =
      running.where((s) => s.key == focusKey).firstOrNull ??
      running.firstOrNull;
  Session? next;
  for (final s in sessions) {
    if (!s.start.isAfter(now) || s.attended) continue;
    if (s.key == current?.key) continue;
    if (hasFocusSession?.call(s.timeBlockId, s.originalDate) ?? false) {
      continue;
    }
    next = s;
    break;
  }
  return NowAndNext(current: current, next: next);
}

/// How many days ahead (after today) overlapping sessions are looked for.
const todayConflictLookAheadDays = 7;

/// Two sessions (of any projects) whose times intersect on the same day.
class SessionConflict {
  /// The one that starts first ([compareSessions]).
  final Session first;
  final Session second;

  const SessionConflict(this.first, this.second);

  /// The day both take place.
  DateTime get date => first.date;

  /// Stable identity of the pair (for dismissing the warning).
  String get key => '${first.key}+${second.key}';

  @override
  bool operator ==(Object other) =>
      other is SessionConflict &&
      other.first == first &&
      other.second == second;

  @override
  int get hashCode => Object.hash(first, second);

  @override
  String toString() => 'SessionConflict($first, $second)';
}

/// Every pair of sessions that overlap (`timesOverlap`, touching ends do
/// not) from today to [days] days ahead, across all projects that are not
/// archived, with moves and skips applied. A pair whose shared time has
/// already passed at [now] is left out (nothing to fix any more).
///
/// Sorted by day, then by the first session, then the second.
List<SessionConflict> upcomingSessionConflicts(
  ProjectsData data, {
  required DateTime now,
  int days = todayConflictLookAheadDays,
}) {
  final today = dateOnly(now);
  final sessions = [
    for (final s in sessionsInRange(
      data,
      from: today,
      to: addDays(today, days),
      includeArchivedProjects: false,
    ))
      if (data.project(s.projectId) != null) s,
  ];
  final out = <SessionConflict>[];
  for (var i = 0; i < sessions.length; i++) {
    final a = sessions[i];
    for (var j = i + 1; j < sessions.length; j++) {
      final b = sessions[j];
      if (b.date != a.date) break; // Sorted by date first.
      if (!timesOverlap(a.startTime, a.endTime, b.startTime, b.endTime)) {
        continue;
      }
      // The shared time ends at the earlier end.
      final sharedEnd = a.end.isBefore(b.end) ? a.end : b.end;
      if (!sharedEnd.isAfter(now)) continue;
      out.add(SessionConflict(a, b));
    }
  }
  return out;
}

/// The number of distinct time blocks involved in [conflicts].
int conflictingBlockCount(Iterable<SessionConflict> conflicts) => {
  for (final c in conflicts) ...[c.first.timeBlockId, c.second.timeBlockId],
}.length;

/// `"1 h 20 min left"`, `"45 min left"` (minutes rounded up).
String timeLeftLabel(Session session, DateTime now) {
  final left = session.end.difference(now);
  final minutes = (left.inSeconds / 60).ceil();
  if (minutes <= 0) return 'Ending now';
  if (minutes < 60) return '$minutes min left';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h h left' : '$h h $m min left';
}

/// Whether [goal] is active: live, not done, in a live project that is not
/// archived.
bool isActiveGoal(Goal goal, ProjectsData data) {
  if (goal.isDeleted || goal.isDone) return false;
  final project = data.project(goal.projectId);
  return project != null && !project.isDeleted && !project.archived;
}

/// A plan task due on the Today tab, with its goal and project.
class TodayTask {
  final PlanTask task;
  final Goal goal;
  final Project project;

  const TodayTask({
    required this.task,
    required this.goal,
    required this.project,
  });

  /// Due before [today] and still open.
  bool isOverdue(DateTime today) =>
      task.deliveryDate!.isBefore(dateOnly(today));
}

/// The open plan tasks of the active goals ([isActiveGoal]) due on or
/// before [today] (overdue ones stay until done), earliest first, then in
/// plan order.
List<TodayTask> tasksDueToday(ProjectsData data, DateTime today) {
  final day = dateOnly(today);
  final out = <TodayTask>[];
  for (final t in data.planTasks) {
    final due = t.deliveryDate;
    if (t.isDeleted || t.done || due == null) continue;
    if (dateOnly(due).isAfter(day)) continue;
    final goal = data.goal(t.goalId);
    if (goal == null || !isActiveGoal(goal, data)) continue;
    out.add(
      TodayTask(task: t, goal: goal, project: data.project(goal.projectId)!),
    );
  }
  out.sort((a, b) {
    final c = dateOnly(
      a.task.deliveryDate!,
    ).compareTo(dateOnly(b.task.deliveryDate!));
    if (c != 0) return c;
    final p = a.task.position.compareTo(b.task.position);
    return p != 0 ? p : a.task.id.compareTo(b.task.id);
  });
  return out;
}

/// Whether a due habit shows on the Today tab: habits of an active goal,
/// plus the "Not linked to a goal" ones (no goal, or a goal not on this
/// device yet). Habits of a finished, deleted or archived goal are left to
/// All habits.
bool isTodayHabit(Habit habit, ProjectsData data) {
  final goalId = habit.goalId;
  if (goalId == null) return true;
  final goal = data.goal(goalId);
  if (goal == null) return true;
  return isActiveGoal(goal, data);
}

/// [due] filtered with [isTodayHabit], order kept.
List<Habit> todayHabits(List<Habit> due, ProjectsData data) => [
  for (final h in due)
    if (isTodayHabit(h, data)) h,
];
