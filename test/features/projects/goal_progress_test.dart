import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/features/focus/models/focus_session.dart';
import 'package:habit_quest/features/projects/domain/goal_progress.dart';
import 'package:habit_quest/features/projects/models/goal.dart';
import 'package:habit_quest/features/projects/models/projects_data.dart';
import 'package:habit_quest/features/projects/models/session_mark.dart';
import 'package:habit_quest/features/projects/models/session_override.dart';

import 'helpers.dart';

// Goal "Exam" in p1, created Mon 7 Dec 2026, due Sun 20 Dec 2026.
final exam = Goal(
  id: 'g1',
  projectId: 'p1',
  title: 'Exam',
  deadline: DateTime(2026, 12, 20),
  createdAt: DateTime(2026, 12, 7, 12),
);

final stamp = DateTime.utc(2026, 12, 1);

SessionMark attended(String block, DateTime day, {bool yes = true}) =>
    SessionMark(timeBlockId: block, date: day, attended: yes, updatedAt: stamp);

SessionOverride skipped(String block, DateTime day) => SessionOverride(
  timeBlockId: block,
  date: day,
  kind: SessionOverrideKind.skipped,
  updatedAt: stamp,
);

SessionOverride shrunk(String block, DateTime day) => SessionOverride(
  timeBlockId: block,
  date: day,
  kind: SessionOverrideKind.shrunk,
  updatedAt: stamp,
);

SessionOverride moved(String block, DateTime day, DateTime to) =>
    SessionOverride.moved(
      timeBlockId: block,
      date: day,
      newDate: to,
      startTime: hm('14:00'),
      endTime: hm('14:30'),
      updatedAt: stamp,
    );

FocusSession focus(
  String id,
  String block,
  DateTime day, {
  required DateTime start,
  required Duration planned,
  Duration paused = Duration.zero,
  DateTime? ended,
}) => FocusSession(
  id: id,
  timeBlockId: block,
  date: day,
  startedAt: start,
  plannedEnd: start.add(planned).add(paused),
  pausedSeconds: paused.inSeconds,
  endedAt: ended,
  outcome: ended == null ? null : FocusOutcome.finished,
  createdAt: start,
  updatedAt: start,
);

ProjectsData data({
  List<SessionMark> marks = const [],
  List<SessionOverride> overrides = const [],
  List<Goal>? goals,
  bool archived = false,
}) => ProjectsData.fromRecords(
  projects: [
    project('p1', name: 'Study', archived: archived),
    project('p2'),
  ],
  goals: goals ?? [exam],
  timeBlocks: [
    // Mon / Wed / Fri 10:00–11:00, since January.
    weekly('b1', days: {1, 3, 5}, start: '10:00', end: '11:00'),
    // Tuesdays 18:00–19:30, from 14 Dec only.
    weekly(
      'b3',
      days: {2},
      start: '18:00',
      end: '19:30',
      startDate: DateTime(2026, 12, 14),
    ),
    // Another project: never counted.
    weekly('b2', projectId: 'p2', days: {1, 2, 3, 4, 5, 6, 7}),
  ],
  sessionMarks: marks,
  sessionOverrides: overrides,
);

void main() {
  group('countdown (one shared days-left rule)', () {
    final today = DateTime(2026, 12, 16, 22, 15);

    test('days left by calendar day, whatever the time of day', () {
      expect(daysLeftUntil(DateTime(2026, 12, 20), today), 4);
      expect(daysLeftUntil(DateTime(2026, 12, 17), today), 1);
      expect(daysLeftUntil(DateTime(2026, 12, 16), today), 0);
      expect(daysLeftUntil(DateTime(2026, 12, 14), today), -2);
      expect(daysLeftUntil(null, today), isNull);
    });

    test('DST changes never shift it', () {
      // Clocks change in Europe on 28 Mar 2027 and 31 Oct 2027.
      expect(
        daysLeftUntil(DateTime(2027, 3, 30), DateTime(2027, 3, 27, 23)),
        3,
      );
      expect(
        daysLeftUntil(DateTime(2027, 11, 2), DateTime(2027, 10, 30, 1)),
        3,
      );
    });

    test('calm copy: days left, due today, passed, no deadline', () {
      expect(countdownText(DateTime(2027, 1, 22), today), '37 days left');
      expect(countdownText(DateTime(2026, 12, 17), today), '1 day left');
      expect(countdownText(DateTime(2026, 12, 16), today), 'Due today');
      expect(
        countdownText(DateTime(2026, 12, 1), today),
        'The date has passed',
      );
      expect(countdownText(null, today), isNull);
    });
  });

  group('sessions done of needed', () {
    test('the project blocks from goal creation (or block start) to the '
        'deadline', () {
      // b1: 7, 9, 11, 14, 16, 18 Dec; b3: 15 Dec. b2 is another project.
      final p = goalSessionProgress(exam, data());
      expect(p, const SessionProgress(done: 0, needed: 7));
      expect(p.text, '0 of 7 sessions done');
      expect(p.fraction, 0);
    });

    test('attended marks count as done (marks outside the window do not)', () {
      final p = goalSessionProgress(
        exam,
        data(
          marks: [
            attended('b1', DateTime(2026, 12, 7)),
            attended('b1', DateTime(2026, 12, 11)),
            attended('b3', DateTime(2026, 12, 15)),
            attended('b1', DateTime(2026, 12, 14), yes: false), // un-marked
            attended('b1', DateTime(2026, 12, 4)), // before the goal
          ],
        ),
      );
      expect(p, const SessionProgress(done: 3, needed: 7));
      expect(p.text, '3 of 7 sessions done');
    });

    test('overrides: skipped is not needed, moved counts where it now is, '
        'shrunk stays', () {
      final p = goalSessionProgress(
        exam,
        data(
          overrides: [
            skipped('b1', DateTime(2026, 12, 9)),
            // Moved past the deadline: out.
            moved('b1', DateTime(2026, 12, 18), DateTime(2026, 12, 21)),
            // From after the deadline (Mon 21) into the window: in.
            moved('b1', DateTime(2026, 12, 21), DateTime(2026, 12, 19)),
            shrunk('b1', DateTime(2026, 12, 11)),
          ],
          marks: [
            attended('b1', DateTime(2026, 12, 9)), // skipped: not counted
            attended('b1', DateTime(2026, 12, 11)), // shrunk: still there
          ],
        ),
      );
      // 7 − skipped − moved out + moved in = 6.
      expect(p, const SessionProgress(done: 1, needed: 6));
    });

    test('updates when a session is marked attended, and never depends on '
        'the clock (a missed day changes nothing)', () {
      final before = goalSessionProgress(exam, data());
      final after = goalSessionProgress(
        exam,
        data(marks: [attended('b1', DateTime(2026, 12, 16))]),
      );
      expect(before.done, 0);
      expect(after.done, 1);
      expect(after.needed, before.needed);
    });

    test('nothing planned, or a goal created after its date', () {
      final early = Goal(
        id: 'g2',
        projectId: 'p2',
        title: 'Late',
        deadline: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 12, 7, 12),
      );
      expect(goalSessionProgress(early, data()), SessionProgress.none);
      expect(SessionProgress.none.text, 'No sessions planned before the date');
      expect(
        const SessionProgress(done: 1, needed: 1).text,
        '1 of 1 session done',
      );
      expect(const SessionProgress(done: 3, needed: 2).fraction, 1);
    });
  });

  group('hours bank', () {
    final d7 = DateTime(2026, 12, 7),
        d11 = DateTime(2026, 12, 11),
        d14 = DateTime(2026, 12, 14),
        d15 = DateTime(2026, 12, 15);
    final focusSessions = [
      // 14 Dec: 40 minutes focused (45 elapsed, a 5-minute pause), not
      // marked attended (abandoned early).
      focus(
        'f1',
        'b1',
        d14,
        start: DateTime(2026, 12, 14, 10),
        planned: const Duration(hours: 1),
        paused: const Duration(minutes: 5),
        ended: DateTime(2026, 12, 14, 10, 45),
      ),
      // 11 Dec: the "10 minutes now" shrink, done in full.
      focus(
        'f2',
        'b1',
        d11,
        start: DateTime(2026, 12, 11, 15),
        planned: const Duration(minutes: 10),
        ended: DateTime(2026, 12, 11, 15, 10),
      ),
      // Another project's block: not counted.
      focus(
        'f3',
        'b2',
        d14,
        start: DateTime(2026, 12, 14, 10),
        planned: const Duration(hours: 3),
        ended: DateTime(2026, 12, 14, 13),
      ),
    ];
    final marks = [
      attended('b1', d7), // no focus session: the block's 60 minutes
      attended('b1', d11), // has a focus session: its 10 minutes only
      attended('b3', d15), // 90 minutes
      attended('b1', DateTime(2026, 11, 30)), // before the goal: no
    ];

    test('focus time where a focus session ran, the session length where '
        'it was only marked attended', () {
      final bank = goalHoursBank(
        exam,
        data(marks: marks),
        focusSessions,
        now: DateTime(2026, 12, 16, 9),
      );
      expect(bank, const Duration(minutes: 40 + 60 + 10 + 90));
      expect(formatHoursBank(bank), '3.3 hours');
      expect(hoursBankText(bank, 'Exam'), '3.3 hours toward Exam');
    });

    test('a moved session marked attended counts its new length', () {
      final bank = goalHoursBank(
        exam,
        data(
          marks: [attended('b1', d7)],
          overrides: [moved('b1', d7, DateTime(2026, 12, 8))],
        ),
        const [],
        now: DateTime(2026, 12, 16),
      );
      expect(bank, const Duration(minutes: 30));
    });

    test('never decreases as days pass, missed sessions included', () {
      var last = Duration.zero;
      // 16 → 19 Dec: the Wed and Fri sessions are missed (no mark, no focus).
      for (var day = 16; day <= 19; day++) {
        for (final hour in [8, 12, 23]) {
          final bank = goalHoursBank(
            exam,
            data(marks: marks),
            focusSessions,
            now: DateTime(2026, 12, day, hour),
          );
          expect(bank >= last, isTrue, reason: '12-$day $hour:00');
          last = bank;
        }
      }
      expect(last, const Duration(minutes: 200));
    });

    test('a running focus session adds its time as it goes', () {
      final running = focus(
        'f4',
        'b1',
        DateTime(2026, 12, 16),
        start: DateTime(2026, 12, 16, 10),
        planned: const Duration(hours: 1),
      );
      Duration at(int h, int m) => goalHoursBank(exam, data(), [
        running,
      ], now: DateTime(2026, 12, 16, h, m));
      expect(at(10, 20), const Duration(minutes: 20));
      expect(at(10, 50), const Duration(minutes: 50));
      expect(at(12, 0), const Duration(hours: 1)); // capped at its end
    });

    test('formatting', () {
      expect(formatHoursBank(Duration.zero), '0 minutes');
      expect(formatHoursBank(const Duration(minutes: 1)), '1 minute');
      expect(formatHoursBank(const Duration(minutes: 45)), '45 minutes');
      expect(formatHoursBank(const Duration(minutes: 60)), '1 hour');
      expect(formatHoursBank(const Duration(minutes: 89)), '1.4 hours');
      expect(formatHoursBank(const Duration(minutes: 90)), '1.5 hours');
      expect(formatHoursBank(const Duration(minutes: 599)), '9.9 hours');
      expect(
        formatHoursBank(const Duration(hours: 31, minutes: 59)),
        '31 hours',
      );
    });
  });

  group('countdownGoals and goalProgress', () {
    test('active goals with a date today or later, soonest first', () {
      final goals = [
        Goal(
          id: 'late',
          projectId: 'p1',
          title: 'Later',
          deadline: DateTime(2027, 2, 1),
          createdAt: DateTime(2026, 12, 1),
        ),
        exam,
        Goal(
          id: 'done',
          projectId: 'p1',
          title: 'Done',
          deadline: DateTime(2026, 12, 18),
          status: GoalStatus.done,
          createdAt: DateTime(2026, 12, 1),
        ),
        Goal(
          id: 'past',
          projectId: 'p1',
          title: 'Past',
          deadline: DateTime(2026, 12, 15),
          createdAt: DateTime(2026, 12, 1),
        ),
      ];
      final today = DateTime(2026, 12, 16);
      expect(countdownGoals(data(goals: goals), today).map((g) => g.id), [
        'g1',
        'late',
      ]);
      expect(
        countdownGoals(data(goals: goals, archived: true), today),
        isEmpty,
      );
    });

    test('goalProgress puts the three together', () {
      final p = goalProgress(
        exam,
        data(marks: [attended('b1', DateTime(2026, 12, 7))]),
        const [],
        now: DateTime(2026, 12, 16, 9),
      );
      expect(p.countdown, '4 days left');
      expect(p.sessions.text, '1 of 7 sessions done');
      expect(p.hoursText, '1 hour toward Exam');
    });
  });
}
