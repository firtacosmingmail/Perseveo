import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/features/onboarding/domain/block_proposal.dart';
import 'package:habit_quest/features/onboarding/domain/onboarding_options.dart';
import 'package:habit_quest/features/onboarding/models/onboarding_draft.dart';
import 'package:habit_quest/features/projects/models/clock_time.dart';
import 'package:habit_quest/features/projects/models/project.dart';
import 'package:habit_quest/features/projects/models/projects_data.dart';
import 'package:habit_quest/features/projects/models/time_block.dart';

void main() {
  final today = DateTime(2026, 12, 1); // Tuesday
  final created = DateTime.utc(2026, 11, 1);
  final work = Project(id: 'p', name: 'Work', createdAt: created);

  TimeBlock block(String id, Set<int> days, ClockTime s, ClockTime e) =>
      TimeBlock(
        id: id,
        projectId: 'p',
        startTime: s,
        endTime: e,
        recurrence: WeeklyRecurrence(days),
        createdAt: created,
      );

  ProjectsData data(List<TimeBlock> blocks) =>
      ProjectsData.fromRecords(projects: [work], timeBlocks: blocks);

  BlockProposal propose(
    Set<int> days,
    ClockTime start,
    ClockTime end,
    List<TimeBlock> blocks,
  ) => proposeBlocks(
    weekdays: days,
    start: start,
    end: end,
    data: data(blocks),
    today: today,
  );

  group('proposeBlocks', () {
    test('free time: one block at the chosen times for all days', () {
      final p = propose(
          {1, 3, 5}, const ClockTime(8, 0), const ClockTime(8, 45), const []);
      expect(p.blocks, [
        const ProposedBlock(
          start: ClockTime(8, 0),
          end: ClockTime(8, 45),
          weekdays: {1, 3, 5},
        ),
      ]);
      expect(p.hasClashes, isFalse);
      expect(p.overlapMessage, isNull);
    });

    test('a clash is reported but the times are kept (never moved)', () {
      final p = propose({1, 3}, const ClockTime(8, 0), const ClockTime(8, 30), [
        block('b', {3}, const ClockTime(8, 0), const ClockTime(8, 30)),
      ]);
      expect(p.blocks, [
        const ProposedBlock(
          start: ClockTime(8, 0),
          end: ClockTime(8, 30),
          weekdays: {1, 3},
        ),
      ]);
      expect(p.clashes.single.block.id, 'b');
      expect(p.overlapMessage, contains('"Work"'));
      expect(p.overlapMessage, contains('Wed 08:00–08:30'));
    });

    test('an end at or before the start proposes nothing', () {
      expect(
        propose({1}, const ClockTime(9, 0), const ClockTime(9, 0), const [])
            .isEmpty,
        isTrue,
      );
      expect(
        propose({}, const ClockTime(9, 0), const ClockTime(10, 0), const [])
            .isEmpty,
        isTrue,
      );
    });
  });

  group('OnboardingDraft start and end', () {
    test('the end follows the start by the length (a preset)', () {
      const d = OnboardingDraft(partOfDay: PartOfDay.evening, minutes: 60);
      expect(d.effectiveEnd, const ClockTime(20, 0));
      expect(d.effectiveMinutes, 60);
      expect(d.timeProblem, isNull);
    });

    test('a custom end replaces the preset length', () {
      const d = OnboardingDraft(
        partOfDay: PartOfDay.evening,
        endTime: ClockTime(20, 10),
      );
      expect(d.effectiveEnd, const ClockTime(20, 10));
      expect(d.effectiveMinutes, 70);
      final back = OnboardingDraft.fromJson(d.toJson());
      expect(back.endTime, const ClockTime(20, 10));
    });

    test('blocks never cross midnight: refused with a reason', () {
      const late = OnboardingDraft(
        partOfDay: PartOfDay.evening,
        startTime: ClockTime(23, 30),
        minutes: 45,
      );
      expect(late.timeProblem, TimeProblem.pastMidnight);
      expect(late.effectiveEnd, isNull);
      const before = OnboardingDraft(
        partOfDay: PartOfDay.evening,
        startTime: ClockTime(23, 0),
        endTime: ClockTime(0, 30),
      );
      expect(before.timeProblem, TimeProblem.endNotAfterStart);
      expect(before.effectiveEnd, isNull);
      const lastMinute = OnboardingDraft(
        partOfDay: PartOfDay.evening,
        startTime: ClockTime(23, 0),
        endTime: ClockTime(23, 59),
      );
      expect(lastMinute.timeProblem, isNull);
      expect(lastMinute.effectiveEnd, const ClockTime(23, 59));
    });

    test('the draft keeps the edited start', () {
      const d = OnboardingDraft(
        partOfDay: PartOfDay.evening,
        startTime: ClockTime(20, 30),
      );
      final back = OnboardingDraft.fromJson(d.toJson());
      expect(back.startTime, const ClockTime(20, 30));
      expect(back.effectiveStart, const ClockTime(20, 30));
      expect(
        const OnboardingDraft(partOfDay: PartOfDay.evening).effectiveStart,
        const ClockTime(19, 0),
      );
      expect(
        OnboardingDraft.fromJson({'startTime': '25:99'}).startTime,
        isNull,
      );
      expect(PartOfDay.containing(const ClockTime(20, 30)), PartOfDay.evening);
      expect(PartOfDay.containing(const ClockTime(9, 0)), PartOfDay.morning);
    });

  });

  group('proposeBlocks overlap rule', () {
    test('touching ends do not clash (same rule as the overlap check)', () {
      final p = propose({2}, const ClockTime(19, 0), const ClockTime(20, 0), [
        block('b', {2}, const ClockTime(18, 0), const ClockTime(19, 0)),
      ]);
      expect(p.hasClashes, isFalse);
    });

    test('blocks that ended before today are ignored', () {
      final old = TimeBlock(
        id: 'old',
        projectId: 'p',
        startTime: const ClockTime(8, 0),
        endTime: const ClockTime(9, 0),
        recurrence: WeeklyRecurrence({1}),
        endDate: DateTime(2026, 11, 30),
        createdAt: created,
      );
      final p = propose({1}, const ClockTime(8, 0), const ClockTime(8, 45), [
        old,
      ]);
      expect(p.hasClashes, isFalse);
    });
  });

  test('defaultSessionMinutes: "shorter sessions" means 25', () {
    expect(defaultSessionMinutes(const []), 45);
    expect(defaultSessionMinutes(const ['shorter_blocks']), 25);
    expect(
      const OnboardingDraft(helps: ['shorter_blocks']).sessionMinutes,
      25,
    );
    expect(
      const OnboardingDraft(helps: ['shorter_blocks'], minutes: 60)
          .sessionMinutes,
      60,
    );
  });

  test('starter tasks: three per goal type, generic fallback', () {
    for (final t in goalTypes) {
      expect(starterTasksFor(t.id), hasLength(3), reason: t.id);
    }
    expect(starterTasksFor(null), starterTaskTemplates['other']);
    expect(starterTasksFor('unknown'), starterTaskTemplates['other']);
  });

  test('firstWeekSessions: next 7 days, skips today once started', () {
    const blocks = [
      ProposedBlock(
        start: ClockTime(8, 0),
        end: ClockTime(8, 45),
        weekdays: {2, 4},
      ),
    ];
    final at7 = firstWeekSessions(blocks, DateTime(2026, 12, 1, 7));
    expect([for (final s in at7) s.date], [
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 3),
    ]);
    final at9 = firstWeekSessions(blocks, DateTime(2026, 12, 1, 9));
    expect([for (final s in at9) s.date], [DateTime(2026, 12, 3)]);
  });

  test('OnboardingDraft JSON round trip and lenient parsing', () {
    final d = OnboardingDraft(
      step: 4,
      goalType: 'learning',
      goalTitle: 'Pass the exam',
      deadline: DateTime(2027, 1, 15),
      obstacles: const ['tired'],
      obstacleNote: 'Shifts',
      helps: const ['reminders'],
      weekdays: const {2, 4},
      partOfDay: PartOfDay.evening,
      minutes: 60,
      tasks: const ['a', 'b'],
      tasksGoalType: 'learning',
      tasksEdited: true,
    );
    expect(OnboardingDraft.fromJson(d.toJson()), d);
    final junk = OnboardingDraft.fromJson({
      'step': 99,
      'deadline': 'not a date',
      'weekdays': [0, 3, 'x'],
      'partOfDay': 'night',
    });
    expect(junk.step, OnboardingDraft.lastStep);
    expect(junk.deadline, isNull);
    expect(junk.weekdays, {3});
    expect(junk.partOfDay, isNull);
  });
}
