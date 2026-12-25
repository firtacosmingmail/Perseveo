import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/data/models/habit.dart';
import 'package:habit_quest/features/focus/domain/focus_service.dart';
import 'package:habit_quest/features/focus/models/focus_session.dart';
import 'package:habit_quest/features/notifications/inbox/notification_entry.dart';
import 'package:habit_quest/features/notifications/inbox/notification_rules.dart';
import 'package:habit_quest/features/notifications/notification_taps.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_check_providers.dart';
import 'package:habit_quest/features/notifications/reminder_request.dart';
import 'package:habit_quest/features/projects/models/goal.dart';
import 'package:habit_quest/features/projects/models/plan_task.dart';
import 'package:habit_quest/features/projects/models/projects_data.dart';
import 'package:habit_quest/features/projects/models/session_mark.dart';
import 'package:habit_quest/features/projects/models/session_override.dart';

import '../../projects/helpers.dart';
import '../notification_test_helpers.dart';

/// Project p1 with block b1 (weekdays 10:00–11:00); Monday 5 Jan 2026.
void main() {
  final mon = DateTime(2026, 1, 5);
  final stamp = DateTime(2026, 1, 1);

  ReminderRequest req(
    int id,
    DateTime at, {
    ReminderRepeat repeat = ReminderRepeat.once,
  }) => ReminderRequest(
    id: id,
    habitId: 'h$id',
    slot: 0,
    title: 't',
    body: 'b',
    repeat: repeat,
    firstFire: at,
  );

  group('never schedule a past time', () {
    final now = DateTime(2026, 1, 5, 12);

    test('one-shots at or before now are dropped, later ones kept', () {
      final out = futureRequests([
        req(1, DateTime(2026, 1, 5, 9)),
        req(2, now),
        req(3, DateTime(2026, 1, 5, 12, 0, 1)),
      ], now: now);
      expect(out.map((r) => r.id), [3]);
    });

    test('milliseconds do not sneak a past second through', () {
      // The platform schedules to the second: 12:00:00.700 → 12:00:00.
      final out = futureRequests([
        req(1, DateTime(2026, 1, 5, 12, 0, 0, 700)),
      ], now: DateTime(2026, 1, 5, 12, 0, 0, 200));
      expect(out, isEmpty);
    });

    test('a daily / weekly repeat moves to its next occurrence', () {
      final out = futureRequests([
        req(1, DateTime(2026, 1, 2, 8, 30), repeat: ReminderRepeat.daily),
        req(2, DateTime(2025, 12, 22, 9), repeat: ReminderRepeat.weekly),
      ], now: now);
      expect(out[0].firstFire, DateTime(2026, 1, 6, 8, 30));
      expect(out[1].firstFire, DateTime(2026, 1, 12, 9)); // Mondays
      expect(out.every((r) => r.firstFire.isAfter(now)), isTrue);
    });

    test('last and next occurrence', () {
      final first = DateTime(2026, 1, 1, 8, 30);
      expect(
        lastOccurrenceAtOrBefore(first, ReminderRepeat.daily, now),
        DateTime(2026, 1, 5, 8, 30),
      );
      expect(
        lastOccurrenceAtOrBefore(
          first,
          ReminderRepeat.daily,
          DateTime(2026, 1, 5, 8),
        ),
        DateTime(2026, 1, 4, 8, 30),
      );
      expect(lastOccurrenceAtOrBefore(now, ReminderRepeat.once, first), isNull);
      expect(
        nextOccurrenceAfter(first, ReminderRepeat.weekly, now),
        DateTime(2026, 1, 8, 8, 30),
      );
    });
  });

  group('relevance per kind', () {
    ProjectsData data({
      List<SessionMark> marks = const [],
      List<SessionOverride> overrides = const [],
      List<Goal> goals = const [],
      List<PlanTask> tasks = const [],
      bool archived = false,
    }) => ProjectsData.fromRecords(
      projects: [project('p1', archived: archived)],
      timeBlocks: [weekly('b1', days: monFri, start: '10:00', end: '11:00')],
      sessionMarks: marks,
      sessionOverrides: overrides,
      goals: goals,
      planTasks: tasks,
    );

    RelevanceContext ctx(
      DateTime now, {
      ProjectsData? projects,
      FocusSession? focus,
      Habit? habit,
      bool checkedIn = false,
    }) => RelevanceContext(
      now: now,
      data: projects ?? data(),
      activeFocus: focus,
      habit: (id) => habit?.id == id ? habit : null,
      checkedIn: (_, _) => checkedIn,
    );

    NotificationEntry entry(String payload, DateTime at, {int id = 1}) =>
        NotificationEntry(
          notificationId: id,
          payload: payload,
          title: 'T',
          body: 'B',
          firedAt: at,
        );

    String session(ProjectReminderKind kind) => ProjectPayload(
      projectId: 'p1',
      timeBlockId: 'b1',
      date: mon,
      kind: kind,
      blockStart: DateTime(2026, 1, 5, 10),
    ).encode();

    group('time block lead / start', () {
      final start = entry(
        session(ProjectReminderKind.start),
        DateTime(2026, 1, 5, 10),
      );
      final lead = entry(
        session(ProjectReminderKind.lead),
        DateTime(2026, 1, 5, 9, 45),
      );

      test('relevant while the session has not ended', () {
        final c = ctx(DateTime(2026, 1, 5, 10, 30));
        expect(isNotificationRelevant(start, c), isTrue);
        expect(isNotificationRelevant(lead, c), isTrue);
      });

      test('stale once it ended', () {
        final c = ctx(DateTime(2026, 1, 5, 11));
        expect(isNotificationRelevant(start, c), isFalse);
        expect(isNotificationRelevant(lead, c), isFalse);
      });

      test('stale when attended, skipped, moved or archived', () {
        final now = DateTime(2026, 1, 5, 10, 30);
        final attended = data(
          marks: [
            SessionMark(
              timeBlockId: 'b1',
              date: mon,
              attended: true,
              updatedAt: stamp,
            ),
          ],
        );
        final skipped = data(
          overrides: [
            SessionOverride(
              timeBlockId: 'b1',
              date: mon,
              kind: SessionOverrideKind.skipped,
              updatedAt: stamp,
            ),
          ],
        );
        final moved = data(
          overrides: [
            SessionOverride.moved(
              timeBlockId: 'b1',
              date: mon,
              newDate: DateTime(2026, 1, 6),
              startTime: hm('10:00'),
              endTime: hm('11:00'),
              updatedAt: stamp,
            ),
          ],
        );
        for (final d in [attended, skipped, moved, data(archived: true)]) {
          expect(isNotificationRelevant(start, ctx(now, projects: d)), isFalse);
        }
      });

      test('a shrunk session keeps its times', () {
        final shrunk = data(
          overrides: [
            SessionOverride(
              timeBlockId: 'b1',
              date: mon,
              kind: SessionOverrideKind.shrunk,
              updatedAt: stamp,
            ),
          ],
        );
        expect(
          isNotificationRelevant(
            start,
            ctx(DateTime(2026, 1, 5, 10, 20), projects: shrunk),
          ),
          isTrue,
        );
      });
    });

    group('focus phase / Block done', () {
      final active = FocusSession(
        id: 'f1',
        timeBlockId: 'b1',
        date: mon,
        startedAt: DateTime(2026, 1, 5, 10),
        plannedEnd: DateTime(2026, 1, 5, 11),
        createdAt: stamp,
        updatedAt: stamp,
      );
      final phase = entry(
        '${kFocusPayloadPrefix}f1',
        DateTime(2026, 1, 5, 10, 25),
        id: kFocusPhaseNotificationIdBase,
      );
      final done = entry(
        '${kFocusPayloadPrefix}f1',
        DateTime(2026, 1, 5, 11),
        id: kFocusNotificationId,
      );
      final now = DateTime(2026, 1, 5, 11, 5);

      test('kinds', () {
        expect(phase.kind, NotificationKind.phase);
        expect(done.kind, NotificationKind.blockDone);
      });

      test('relevant only while that session is active', () {
        expect(isNotificationRelevant(phase, ctx(now, focus: active)), isTrue);
        expect(isNotificationRelevant(phase, ctx(now)), isFalse);
        final other = FocusSession(
          id: 'f2',
          timeBlockId: 'b1',
          date: mon,
          startedAt: DateTime(2026, 1, 5, 10),
          plannedEnd: DateTime(2026, 1, 5, 11),
          createdAt: stamp,
          updatedAt: stamp,
        );
        expect(isNotificationRelevant(phase, ctx(now, focus: other)), isFalse);
      });

      test('Block done: list only once the session ended', () {
        final ended = active.copyWith(endedAt: () => DateTime(2026, 1, 5, 11));
        expect(isNotificationRelevant(done, ctx(now, focus: ended)), isFalse);
        expect(isNotificationRelevant(done, ctx(now)), isFalse);
      });
    });

    group('goal deadline', () {
      final deadline = DateTime(2026, 1, 8);
      final payload = ProjectPayload(
        projectId: 'p1',
        date: deadline,
        kind: ProjectReminderKind.deadline,
      ).encode();
      final e = entry(payload, DateTime(2026, 1, 5, 9));

      test('relevant up to the end of the deadline day', () {
        final d = data(goals: [goal('g1', deadline: deadline)]);
        expect(
          isNotificationRelevant(e, ctx(DateTime(2026, 1, 8, 23), projects: d)),
          isTrue,
        );
        expect(
          isNotificationRelevant(
            e,
            ctx(DateTime(2026, 1, 9, 0, 1), projects: d),
          ),
          isFalse,
        );
      });

      test('not when the goal is done', () {
        final d = data(
          goals: [goal('g1', deadline: deadline, status: GoalStatus.done)],
        );
        expect(
          isNotificationRelevant(e, ctx(DateTime(2026, 1, 6), projects: d)),
          isFalse,
        );
      });
    });

    group('plan task delivery', () {
      final delivery = DateTime(2026, 1, 6);
      final payload = ProjectPayload(
        projectId: 'p1',
        date: delivery,
        kind: ProjectReminderKind.planTask,
      ).encode();
      final e = entry(payload, DateTime(2026, 1, 5, 9));
      PlanTask task({bool done = false}) => PlanTask(
        id: 't1',
        goalId: 'g1',
        title: 'Draft',
        deliveryDate: delivery,
        done: done,
        createdAt: stamp,
      );
      ProjectsData d({bool done = false}) => data(
        goals: [goal('g1', deadline: DateTime(2026, 2, 1))],
        tasks: [task(done: done)],
      );

      test('until the task is done or its date passes', () {
        expect(
          isNotificationRelevant(
            e,
            ctx(DateTime(2026, 1, 6, 20), projects: d()),
          ),
          isTrue,
        );
        expect(
          isNotificationRelevant(
            e,
            ctx(DateTime(2026, 1, 6, 20), projects: d(done: true)),
          ),
          isFalse,
        );
        expect(
          isNotificationRelevant(
            e,
            ctx(DateTime(2026, 1, 7, 8), projects: d()),
          ),
          isFalse,
        );
      });
    });

    group('habit reminder', () {
      final habit = reminderHabit();
      final e = entry('h1', DateTime(2026, 1, 5, 8, 30));

      test('until the end of that day', () {
        expect(
          isNotificationRelevant(
            e,
            ctx(DateTime(2026, 1, 5, 23), habit: habit),
          ),
          isTrue,
        );
        expect(
          isNotificationRelevant(e, ctx(DateTime(2026, 1, 6, 7), habit: habit)),
          isFalse,
        );
      });

      test('or until the habit is checked in', () {
        expect(
          isNotificationRelevant(
            e,
            ctx(DateTime(2026, 1, 5, 12), habit: habit, checkedIn: true),
          ),
          isFalse,
        );
      });

      test('not for an archived or deleted habit', () {
        final now = DateTime(2026, 1, 5, 12);
        expect(
          isNotificationRelevant(
            e,
            ctx(now, habit: reminderHabit(archived: true)),
          ),
          isFalse,
        );
        expect(isNotificationRelevant(e, ctx(now)), isFalse);
      });
    });

    test('the test notification is never shown again', () {
      final e = entry(kReminderTestPayload, DateTime(2026, 1, 5, 9));
      expect(e.kind, NotificationKind.test);
      expect(
        isNotificationRelevant(e, ctx(DateTime(2026, 1, 5, 9, 1))),
        isFalse,
      );
    });
  });

  group('pick the single banner', () {
    NotificationEntry e(int id, int hour, {bool read = false}) =>
        NotificationEntry(
          notificationId: id,
          payload: 'h$id',
          title: 'T$id',
          body: '',
          firedAt: DateTime(2026, 1, 5, hour),
          read: read,
        );

    test('the most recent relevant one, never more than one', () {
      final missed = [e(1, 8), e(2, 11), e(3, 10), e(4, 9)];
      // #2 (11:00) is stale, so #3 (10:00) wins.
      final pick = pickMissedBanner(missed, (x) => x.notificationId != 2);
      expect(pick?.notificationId, 3);
    });

    test('none when nothing is relevant (or all were read)', () {
      expect(pickMissedBanner([e(1, 8), e(2, 9)], (_) => false), isNull);
      expect(pickMissedBanner([e(1, 8, read: true)], (_) => true), isNull);
      expect(pickMissedBanner(const [], (_) => true), isNull);
    });
  });

  test('the list keeps 14 days and 100 items, newest first', () {
    final now = DateTime(2026, 1, 20, 12);
    final entries = [
      for (var i = 0; i < 130; i++)
        NotificationEntry(
          notificationId: i,
          payload: 'h',
          title: 't',
          body: '',
          firedAt: now.subtract(Duration(hours: i * 3)),
        ),
    ];
    final kept = prunedEntries(entries, now: now);
    expect(kept, hasLength(100));
    expect(kept.first.notificationId, 0);
    final old = prunedEntries([
      NotificationEntry(
        notificationId: 1,
        payload: 'h',
        title: 't',
        body: '',
        firedAt: now.subtract(const Duration(days: 15)),
      ),
    ], now: now);
    expect(old, isEmpty);
  });
}
