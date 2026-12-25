import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/data/repositories/in_memory_habit_repository.dart';
import 'package:habit_quest/features/focus/focus_providers.dart';
import 'package:habit_quest/features/focus/ui/focus_screen.dart';
import 'package:habit_quest/features/game/game_providers.dart';
import 'package:habit_quest/features/habits/habits_screen.dart';
import 'package:habit_quest/features/notifications/notifications_providers.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/models/goal.dart';
import 'package:habit_quest/features/projects/models/plan_task.dart';
import 'package:habit_quest/features/projects/ui/goal_editor_screen.dart';
import 'package:habit_quest/features/projects/ui/time_block_form_sheet.dart';
import 'package:habit_quest/features/today/today_screen.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';
import '../projects/helpers.dart';

/// Wednesday 18 Nov 2026, 09:00.
DateTime clock() => DateTime(2026, 11, 18, 9);

Finder key(String k) => find.byKey(ValueKey(k));

/// p1 "Content": active goal g1 "Videos" with plan task k1 due today and
/// block a1 on Wednesdays 10:00–12:00 (from today, so nothing was missed);
/// p3 "Garden": goal g3 already done.
InMemoryProjectRepository seededRepo() =>
    InMemoryProjectRepository(seed: seededRecords());

ProjectRecords seededRecords() => ProjectRecords(
  projects: [
    project('p1', name: 'Content'),
    project('p3', name: 'Garden'),
  ],
  goals: [
    goal('g1', title: 'Videos', deadline: d(2026, 12, 31)),
    goal(
      'g3',
      projectId: 'p3',
      title: 'Lawn',
      deadline: d(2026, 12, 31),
      status: GoalStatus.done,
    ),
  ],
  planTasks: [
    PlanTask(
      id: 'k1',
      goalId: 'g1',
      title: 'Write script 1',
      deliveryDate: d(2026, 11, 18),
      createdAt: createdOn(2026, 11, 1),
    ),
  ],
  timeBlocks: [
    weekly(
      'a1',
      label: 'Record',
      days: {3},
      start: '10:00',
      end: '12:00',
      startDate: d(2026, 11, 18),
    ),
  ],
);

/// [seededRepo] plus p3 "Garden" block b1 "Call" today only, 11:00–13:00:
/// it overlaps a1 (10:00–12:00) on Wed 18 Nov.
InMemoryProjectRepository overlappingRepo() {
  final base = seededRecords();
  return InMemoryProjectRepository(
    seed: ProjectRecords(
      projects: base.projects,
      goals: base.goals,
      planTasks: base.planTasks,
      timeBlocks: [
        ...base.timeBlocks,
        weekly(
          'b1',
          projectId: 'p3',
          label: 'Call',
          days: {3},
          start: '11:00',
          end: '13:00',
          startDate: d(2026, 11, 18),
          endDate: d(2026, 11, 18),
        ),
      ],
    ),
  );
}

InMemoryHabitRepository habits() => InMemoryHabitRepository(
  habits: [
    habit(id: 'free', name: 'Stretch'),
    habit(id: 'video', name: 'Edit 10 min').copyWith(goalId: () => 'g1'),
    habit(id: 'lawn', name: 'Mow').copyWith(goalId: () => 'g3'),
  ],
);

void main() {
  Future<ProviderContainer> pump(
    WidgetTester tester, {
    InMemoryProjectRepository? projects,
    DateTime Function()? at,
    Size size = const Size(420, 2000),
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return pumpHabitQuestApp(
      tester,
      repository: habits(),
      projectRepository: projects ?? seededRepo(),
      clock: at ?? clock,
      initialLocation: '/today',
      overrides: [
        notificationSchedulerProvider.overrideWithValue(
          FakeNotificationScheduler(),
        ),
      ],
    );
  }

  testWidgets('nothing now, the next block (no Start focus yet), tasks due, '
      'habits of the active goal then "Not linked to a goal"', (tester) async {
    await pump(tester);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.text('Good morning ☀️'), findsOneWidget);

    // What to do now (09:00): nothing yet, above Next block.
    expect(key('today-now-rest'), findsOneWidget);
    expect(
      find.text('Nothing scheduled right now. Take a breather.'),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text('What to do now')).dy,
      lessThan(tester.getTopLeft(find.text('Next block')).dy),
    );

    // Next block: 10:00, not started, so no Start focus.
    expect(key('today-next-block-a1|2026-11-18'), findsOneWidget);
    expect(find.text('Record · Content'), findsOneWidget);
    expect(key('start-focus-a1|2026-11-18'), findsNothing);
    expect(key('today-overlap-warning'), findsNothing);

    // Task due today.
    expect(key('today-task-k1'), findsOneWidget);
    expect(find.text('Write script 1'), findsOneWidget);

    // Habits: the active goal's group, then the unlinked one; the finished
    // goal's habit is left to All habits.
    expect(key('today-habit-group-g1'), findsOneWidget);
    expect(key('today-habit-group-none'), findsOneWidget);
    expect(find.text('Not linked to a goal'), findsOneWidget);
    expect(
      tester.getTopLeft(key('today-habit-group-g1')).dy,
      lessThan(tester.getTopLeft(key('today-habit-group-none')).dy),
    );
    expect(key('habit-card-video'), findsOneWidget);
    expect(key('habit-card-free'), findsOneWidget);
    expect(key('habit-card-lawn'), findsNothing);
    expect(find.text('0/2 done'), findsOneWidget);

    // No game UI.
    expect(find.textContaining('XP'), findsNothing);
    expect(find.textContaining('Level'), findsNothing);
  });

  testWidgets('a block running: shown now with its time left and Start '
      'focus; the last of the day, so a rest note for Next block', (
    tester,
  ) async {
    await pump(tester, at: () => DateTime(2026, 11, 18, 10, 30));
    expect(key('today-now-a1|2026-11-18'), findsOneWidget);
    expect(find.text('10:00–12:00 · 1 h 30 min left'), findsOneWidget);
    expect(key('today-next-rest'), findsOneWidget);
    expect(find.text("That's it for today. Rest well."), findsOneWidget);
    // Next Wednesday's block is pointed to.
    expect(find.textContaining('Next up: Wed 25 Nov · 10:00'), findsOneWidget);

    await tester.tap(key('start-focus-a1|2026-11-18'));
    await tester.pumpAndSettle();
    expect(find.byType(FocusScreen), findsOneWidget);
  });

  testWidgets('a focus timer running on the current block shows its state', (
    tester,
  ) async {
    final c = await pump(tester, at: () => DateTime(2026, 11, 18, 10, 30));
    await c
        .read(focusServiceProvider)
        .start(timeBlockId: 'a1', date: d(2026, 11, 18));
    await tester.pumpAndSettle();
    expect(key('today-now-a1|2026-11-18'), findsOneWidget);
    expect(find.text('Focus running'), findsOneWidget);
  });

  testWidgets('between blocks: rest note now, the next one after it', (
    tester,
  ) async {
    final repo = InMemoryProjectRepository(
      seed: ProjectRecords(
        projects: [project('p1', name: 'Content')],
        timeBlocks: [
          weekly('m1', label: 'Plan', days: {3}, start: '08:00', end: '09:00'),
          weekly('m2', label: 'Edit', days: {3}, start: '14:00', end: '15:00'),
        ],
      ),
    );
    await pump(tester, projects: repo, at: () => DateTime(2026, 11, 18, 9, 30));
    expect(key('today-now-rest'), findsOneWidget);
    expect(key('today-next-block-m2|2026-11-18'), findsOneWidget);
    expect(find.text('Edit · Content'), findsOneWidget);
  });

  testWidgets('small phone, dark theme: running block and overlap warning '
      'fit', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pump(
      tester,
      projects: overlappingRepo(),
      at: () => DateTime(2026, 11, 18, 10, 30),
      size: const Size(320, 640),
    );
    expect(
      Theme.of(tester.element(find.byType(TodayScreen))).brightness,
      Brightness.dark,
    );
    expect(key('today-overlap-warning'), findsOneWidget);
    expect(key('today-now-a1|2026-11-18'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('overlap warning', () {
    testWidgets('shows how many blocks overlap; dismiss hides it', (
      tester,
    ) async {
      await pump(tester, projects: overlappingRepo());
      expect(key('today-overlap-warning'), findsOneWidget);
      expect(find.text('2 time blocks overlap'), findsOneWidget);
      await tester.tap(key('today-overlap-warning-dismiss'));
      await tester.pumpAndSettle();
      expect(key('today-overlap-warning'), findsNothing);
    });

    testWidgets('the sheet lists the pair; skipping one session clears it '
        'and the warning goes away', (tester) async {
      await pump(tester, projects: overlappingRepo());
      await tester.tap(key('today-overlap-warning'));
      await tester.pumpAndSettle();
      expect(key('conflicts-sheet'), findsOneWidget);
      const pair = 'a1|2026-11-18+b1|2026-11-18';
      expect(key('conflict-$pair'), findsOneWidget);
      final sheet = find.byKey(const ValueKey('conflicts-sheet'));
      expect(
        find.descendant(of: sheet, matching: find.text('Record · Content')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Call · Garden')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('Wed 18 Nov')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.text('11:00–13:00')),
        findsOneWidget,
      );

      await tester.tap(key('conflict-move-$pair-b1|2026-11-18'));
      await tester.pumpAndSettle();
      expect(key('missed-block-sheet'), findsOneWidget);
      // The conflict wording: no "Do 10 minutes now".
      expect(key('missed-block-shrink'), findsNothing);
      expect(find.text('Skip just this one'), findsOneWidget);
      await tester.tap(key('missed-block-let-go'));
      await tester.pumpAndSettle();

      expect(key('conflicts-none'), findsOneWidget);
      expect(key('conflict-$pair'), findsNothing);
      // Close the sheet: no warning left on Today.
      Navigator.of(tester.element(key('conflicts-sheet'))).pop();
      await tester.pumpAndSettle();
      expect(key('today-overlap-warning'), findsNothing);
    });

    testWidgets('"Edit block" opens the time block editor', (tester) async {
      await pump(tester, projects: overlappingRepo());
      await tester.tap(key('today-overlap-warning'));
      await tester.pumpAndSettle();
      await tester.tap(
        key('conflict-edit-a1|2026-11-18+b1|2026-11-18-a1|2026-11-18'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TimeBlockFormSheet), findsOneWidget);
    });
  });

  testWidgets('ticking a task off and checking a habit in', (tester) async {
    await pump(tester);
    await tester.tap(key('today-task-done-k1'));
    await tester.pumpAndSettle();
    expect(key('today-task-k1'), findsNothing);

    await tester.tap(key('checkin-video'));
    await tester.pumpAndSettle();
    expect(find.text('1/2 done'), findsOneWidget);
  });

  testWidgets('a task opens its goal; All habits lists every habit', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Write script 1'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalEditorScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(key('today-all-habits'));
    await tester.tap(key('today-all-habits'));
    await tester.pumpAndSettle();
    expect(find.byType(HabitsScreen), findsOneWidget);
    expect(key('habit-card-lawn'), findsOneWidget);
  });

  testWidgets('nothing planned: a way to plan a block', (tester) async {
    await pump(tester, projects: InMemoryProjectRepository());
    expect(key('today-no-block'), findsOneWidget);
    expect(find.text('No goal yet'), findsOneWidget);
    // Without goals every habit is unlinked: one plain list, no group label.
    expect(key('today-habit-group-none'), findsNothing);
    expect(key('habit-card-free'), findsOneWidget);
  });

  testWidgets('the game engine still runs behind Today', (tester) async {
    final c = await pump(tester);
    await tester.tap(key('checkin-free'));
    await tester.pumpAndSettle();
    expect(c.read(gameProfileProvider).xp, greaterThan(0));
  });
}
