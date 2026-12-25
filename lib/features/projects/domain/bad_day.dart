/// The bad-day kit (issue #59, docs/PROJECTS.md "Bad-day kit"): pure rules
/// for when to offer a lighter plan, the two-week check-in and a fresh
/// start, and the shape of a lighter block. Every function takes the clock
/// as a parameter, so tests use a fixed `now`.
///
/// Wording rule (same as the "plans change" sheet): nothing the user sees
/// says "missed", "failed" or anything about streaks.
library;

import '../../../core/utils/dates.dart';
import '../../onboarding/domain/onboarding_options.dart';
import '../../onboarding/models/goal_profile.dart';
import '../models/clock_time.dart';
import '../models/goal.dart';
import '../models/projects_data.dart';
import '../models/time_block.dart';
import 'goal_progress.dart';
import 'missed_block.dart';
import 'sessions.dart';

// Past sessions of a project --------------------------------------------------

/// One past session of a project and whether it happened.
class PastSessionOutcome {
  /// `Session.key` (`timeBlockId|original day`).
  final String key;

  /// When it ended (at its current place; a skipped one at its planned
  /// place).
  final DateTime end;

  /// Attended, a focus session was run on it, or shrunk (10 minutes done).
  final bool kept;

  const PastSessionOutcome({
    required this.key,
    required this.end,
    required this.kept,
  });

  @override
  String toString() => 'PastSessionOutcome($key, ${kept ? 'kept' : 'not'})';
}

/// The sessions of [projectId]'s time blocks that ended in `[from, now]`
/// (by end time, oldest first), each kept or not:
///
/// * **skipped** ("Let it go", a skipped override): not kept;
/// * **missed** (`isMissedSession`: ended, not attended, no focus session):
///   not kept;
/// * attended, focused on, or shrunk: kept.
///
/// Sessions whose ORIGINAL day is before [from] are left out.
List<PastSessionOutcome> pastSessionOutcomes(
  ProjectsData data,
  String projectId, {
  required DateTime from,
  required DateTime now,
  required HasFocusSession hasFocusSession,
}) {
  final first = dateOnly(from);
  final out = <PastSessionOutcome>[];
  for (final block in data.timeBlocksOf(projectId)) {
    for (final d in sessionDates(block, from: first, to: dateOnly(now))) {
      final key = '${block.id}|${dateKey(d)}';
      final o = data.sessionOverride(block.id, d);
      if (o != null && o.isSkipped) {
        final end = block.endTime.on(d);
        if (end.isAfter(now)) continue;
        out.add(PastSessionOutcome(key: key, end: end, kept: false));
        continue;
      }
      if (o != null && o.isShrunk) {
        final end = block.endTime.on(d);
        if (end.isAfter(now)) continue;
        out.add(PastSessionOutcome(key: key, end: end, kept: true));
        continue;
      }
      final end = o != null && o.isMoved
          ? o.endTime!.on(o.newDate!)
          : block.endTime.on(d);
      if (end.isAfter(now)) continue;
      final kept = data.isAttended(block.id, d) || hasFocusSession(block.id, d);
      out.add(PastSessionOutcome(key: key, end: end, kept: kept));
    }
  }
  out.sort((a, b) {
    final c = a.end.compareTo(b.end);
    return c != 0 ? c : a.key.compareTo(b.key);
  });
  return out;
}

/// How many sessions in a row (not kept) trigger the lighter-plan offer.
const kShrinkAfterInARow = 2;

/// How far back the run of sessions is looked for.
const kShrinkLookbackDays = 28;

/// The run of sessions of [projectId] that did not happen, at the end of
/// its past sessions, when it is at least [kShrinkAfterInARow] long; else
/// `null`. The run's first key identifies it: the offer is made once per
/// run, and a kept session starts over. Sessions before [since] (a fresh
/// start) are not looked at.
List<PastSessionOutcome>? trailingSkipRun(
  ProjectsData data,
  String projectId, {
  required DateTime now,
  required HasFocusSession hasFocusSession,
  DateTime? since,
}) {
  var from = addDays(dateOnly(now), -kShrinkLookbackDays);
  if (since != null && dateOnly(since).isAfter(from)) from = dateOnly(since);
  final all = pastSessionOutcomes(
    data,
    projectId,
    from: from,
    now: now,
    hasFocusSession: hasFocusSession,
  );
  var i = all.length;
  while (i > 0 && !all[i - 1].kept) {
    i--;
  }
  final run = all.sublist(i);
  return run.length >= kShrinkAfterInARow ? run : null;
}

// Lighter blocks --------------------------------------------------------------

/// The time blocks of [projectId] that still have sessions after [today]
/// (open-ended or ending later), i.e. those a lighter plan can change.
List<TimeBlock> lightenableBlocks(
  ProjectsData data,
  String projectId,
  DateTime today,
) {
  final day = dateOnly(today);
  return [
    for (final b in data.timeBlocksOf(projectId))
      if (b.endDate == null || b.endDate!.isAfter(day)) b,
  ];
}

/// Session lengths offered by "Shorter sessions", in minutes.
const kLighterLengths = [15, 20, 25, 30, 45, 60, 75, 90, 120];

/// Up to three shorter lengths for a block of [minutes], longest first
/// (the first is the suggestion: 45 → 30, 25, 20).
List<int> shorterLengths(int minutes) {
  final shorter = kLighterLengths.where((m) => m < minutes).toList().reversed;
  return shorter.take(3).toList();
}

/// [block]'s recurrence keeping only [days] (ISO weekdays or month days).
/// Throws [ArgumentError] when [days] is empty or not fewer than now.
BlockRecurrence fewerDays(BlockRecurrence recurrence, Set<int> days) {
  final current = recurrenceDays(recurrence);
  final kept = days.intersection(current);
  if (kept.isEmpty || kept.length >= current.length) {
    throw ArgumentError.value(days, 'days', 'must keep some, but fewer');
  }
  return switch (recurrence) {
    WeeklyRecurrence() => WeeklyRecurrence(kept),
    MonthlyRecurrence() => MonthlyRecurrence(kept),
  };
}

/// The days a recurrence repeats on (ISO weekdays or month days).
Set<int> recurrenceDays(BlockRecurrence r) => switch (r) {
  WeeklyRecurrence(:final weekdays) => weekdays,
  MonthlyRecurrence(:final monthDays) => monthDays,
};

/// [start] plus [minutes], or `null` past the end of the day.
ClockTime? endAfter(ClockTime start, int minutes) {
  final m = start.minutesOfDay + minutes;
  if (minutes <= 0 || m >= 24 * 60) return null;
  return ClockTime(m ~/ 60, m % 60);
}

// The two-week check-in -------------------------------------------------------

/// The check-in is offered between these days after the goal was created
/// (inclusive).
const kCheckInFromDay = 10;
const kCheckInToDay = 14;

/// Whether [goal] is in its check-in window at [today]: 10 to 14 days after
/// the day it was created.
bool inCheckInWindow(Goal goal, DateTime today) {
  final days = daysBetween(goalWindowStart(goal), dateOnly(today));
  return days >= kCheckInFromDay && days <= kCheckInToDay;
}

/// The user's own words from the setup wizard (the goal's profile), as the
/// lines the check-in quotes, or `null` when there is nothing to quote.
/// Option ids are shown with their wizard label (unknown ids are left out);
/// the free-text note is quoted as written.
List<String>? checkInQuoteLines(GoalProfile? profile) {
  if (profile == null || profile.isDeleted) return null;
  String quoted(Iterable<String> labels) =>
      labels.map((l) => '“$l”').join(', ');
  final obstacles = [
    for (final id in profile.obstacles) ?optionLabel(obstacleOptions, id),
  ];
  final helps = [for (final id in profile.helps) ?optionLabel(helpOptions, id)];
  final note = profile.obstacleNote;
  final lines = [
    if (obstacles.isNotEmpty) 'What gets in the way: ${quoted(obstacles)}',
    if (note != null) 'In your words: “$note”',
    if (helps.isNotEmpty) 'What would help: ${quoted(helps)}',
  ];
  return lines.isEmpty ? null : lines;
}

/// Shown on the check-in when the goal has no setup answers.
const kCheckInNeutralLine =
    'Two weeks is a good moment to check that the plan still fits your days.';

// Fresh starts ----------------------------------------------------------------

/// The natural boundary a fresh start is offered at.
enum FreshStartBoundary {
  /// A new week (Monday to Wednesday of it).
  monday,

  /// Four weeks left before a goal's date (28 to 22 days left).
  fourWeeksLeft,
}

/// A fresh start that can be offered now.
class FreshStartOffer {
  final FreshStartBoundary boundary;

  /// Stable id of the boundary: `monday|<yyyy-MM-dd of the Monday>` or
  /// `4w|<goalId>`; each is offered once.
  final String id;

  /// The goal, for [FreshStartBoundary.fourWeeksLeft].
  final Goal? goal;

  const FreshStartOffer({required this.boundary, required this.id, this.goal});

  @override
  String toString() => 'FreshStartOffer($id)';
}

/// The Monday boundary is offered on its first days (Monday, Tuesday,
/// Wednesday), so a user who does not open the app on Monday still gets it.
const kMondayBoundaryDays = 3;

/// "Four weeks left": offered while the days left are in this range.
const kFourWeeksLeftMax = 28;
const kFourWeeksLeftMin = 22;

/// The boundaries open at [today], "four weeks left" first (soonest date
/// first), then the week's Monday.
List<FreshStartOffer> openBoundaries(ProjectsData data, DateTime today) {
  final day = dateOnly(today);
  final out = <FreshStartOffer>[];
  for (final g in countdownGoals(data, day)) {
    final left = daysLeftUntil(g.deadline, day)!;
    if (left <= kFourWeeksLeftMax && left >= kFourWeeksLeftMin) {
      out.add(
        FreshStartOffer(
          boundary: FreshStartBoundary.fourWeeksLeft,
          id: '4w|${g.id}',
          goal: g,
        ),
      );
    }
  }
  if (day.weekday - DateTime.monday < kMondayBoundaryDays) {
    out.add(
      FreshStartOffer(
        boundary: FreshStartBoundary.monday,
        id: 'monday|${dateKey(startOfIsoWeek(day))}',
      ),
    );
  }
  return out;
}

/// How far back a fresh start looks for sessions to tuck away.
const kFreshStartLookbackDays = 7;

/// Whether [sessionDay] is hidden by a fresh start taken on [freshStart]:
/// the sessions that did not happen before that day are hidden (UI only).
bool hiddenByFreshStart(DateTime sessionDay, DateTime? freshStart) =>
    freshStart != null && dateOnly(sessionDay).isBefore(dateOnly(freshStart));

/// Sessions of non-archived projects that slipped by (`isMissedSession`) in
/// the last [kFreshStartLookbackDays] days before [now]'s day and are not
/// hidden by [freshStart] yet: what a fresh start would tuck away.
int sessionsToTuckAway(
  ProjectsData data, {
  required DateTime now,
  required HasFocusSession hasFocusSession,
  DateTime? freshStart,
}) {
  final today = dateOnly(now);
  return sessionsInRange(
        data,
        from: addDays(today, -kFreshStartLookbackDays),
        to: addDays(today, -1),
        includeArchivedProjects: false,
      )
      .where(
        (s) =>
            !hiddenByFreshStart(s.date, freshStart) &&
            isMissedSession(s, now: now, hasFocusSession: hasFocusSession),
      )
      .length;
}

// What to offer now -----------------------------------------------------------

/// One prompt of the bad-day kit.
sealed class BadDayPrompt {
  /// The id remembered once it was shown, so it is never shown again.
  String get id;
}

/// "Make the plan lighter" after two sessions in a row did not happen.
final class ShrinkOfferPrompt extends BadDayPrompt {
  final String projectId;

  /// The block of the run's last session (preselected in the sheet).
  final String timeBlockId;

  /// The run's first session key.
  final String runKey;

  ShrinkOfferPrompt({
    required this.projectId,
    required this.timeBlockId,
    required this.runKey,
  });

  @override
  String get id => 'shrink|$projectId|$runKey';
}

/// The two-week check-in of a goal.
final class CheckInPrompt extends BadDayPrompt {
  final Goal goal;

  CheckInPrompt(this.goal);

  @override
  String get id => 'checkin|${goal.id}';
}

/// A fresh start at a natural boundary.
final class FreshStartPrompt extends BadDayPrompt {
  final FreshStartOffer offer;

  FreshStartPrompt(this.offer);

  @override
  String get id => 'fresh|${offer.id}';
}

/// The one bad-day prompt to show now, or `null`. At most one per app open,
/// in this order: a lighter plan (two sessions in a row did not happen), the
/// two-week check-in, a fresh start. Prompts already shown ([wasShown], by
/// [BadDayPrompt.id]) are never shown again.
///
/// * Lighter plan: per non-archived project with blocks that still have
///   future sessions ([lightenableBlocks]), the [trailingSkipRun] since the
///   fresh start; once per run.
/// * Check-in: a live, not-done goal of a non-archived project with future
///   sessions, 10–14 days after it was created ([inCheckInWindow]); once per
///   goal.
/// * Fresh start: an open boundary ([openBoundaries]) when there is
///   something to tuck away ([sessionsToTuckAway] > 0); once per boundary.
BadDayPrompt? nextBadDayPrompt(
  ProjectsData data, {
  required DateTime now,
  required HasFocusSession hasFocusSession,
  required bool Function(String promptId) wasShown,
  DateTime? freshStart,
}) {
  final today = dateOnly(now);
  final live = [
    for (final p in data.projects)
      if (!p.archived && lightenableBlocks(data, p.id, today).isNotEmpty) p,
  ];

  for (final p in live) {
    final run = trailingSkipRun(
      data,
      p.id,
      now: now,
      hasFocusSession: hasFocusSession,
      since: freshStart,
    );
    if (run == null) continue;
    final last = run.last.key;
    final prompt = ShrinkOfferPrompt(
      projectId: p.id,
      timeBlockId: last.substring(0, last.lastIndexOf('|')),
      runKey: run.first.key,
    );
    if (!wasShown(prompt.id)) return prompt;
  }

  final liveIds = {for (final p in live) p.id};
  final goals = [
    for (final g in data.goals)
      if (!g.isDone &&
          liveIds.contains(g.projectId) &&
          inCheckInWindow(g, today))
        g,
  ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  for (final g in goals) {
    final prompt = CheckInPrompt(g);
    if (!wasShown(prompt.id)) return prompt;
  }

  final toTuck = sessionsToTuckAway(
    data,
    now: now,
    hasFocusSession: hasFocusSession,
    freshStart: freshStart,
  );
  if (toTuck > 0) {
    for (final offer in openBoundaries(data, today)) {
      final prompt = FreshStartPrompt(offer);
      if (!wasShown(prompt.id)) return prompt;
    }
  }
  return null;
}
