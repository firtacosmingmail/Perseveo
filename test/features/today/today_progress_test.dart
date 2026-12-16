import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_events.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/theme/app_theme.dart';
import 'package:habit_quest/data/repositories/in_memory_habit_repository.dart';
import 'package:habit_quest/features/focus/models/focus_session.dart';
import 'package:habit_quest/features/notifications/notifications_providers.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/models/goal.dart';
import 'package:habit_quest/features/projects/models/session_mark.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';
import 'package:habit_quest/features/projects/ui/goal_editor_screen.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';
import '../projects/helpers.dart';

/// Wednesday 16 Dec 2026, 09:00.
DateTime clock() => DateTime(2026, 12, 16, 9);

Finder key(String k) => find.byKey(ValueKey(k));

/// p1 "Study": goal g1 "Exam" created Mon 7 Dec, due Fri 22 Jan 2027 (37
/// days left), block b1 Mon/Wed/Fri 10:00–11:00. Mon 7 Dec was attended
/// (marked only: 1 hour); 14 Dec had a 30-minute focus session. p2 "Book":
/// goal g2 due later. A done goal and an archived project are not shown.
InMemoryProjectRepository seededRepo() => InMemoryProjectRepository(
  seed: ProjectRecords(
    projects: [
      project('p1', name: 'Study'),
      project('p2', name: 'Book'),
      project('p3', name: 'Old', archived: true),
    ],
    goals: [
      Goal(
        id: 'g1',
        projectId: 'p1',
        title: 'Exam',
        deadline: d(2027, 1, 22),
        createdAt: DateTime(2026, 12, 7, 12),
      ),
      Goal(
        id: 'g2',
        projectId: 'p2',
        title: 'Draft',
        deadline: d(2027, 3, 1),
        createdAt: DateTime(2026, 12, 7, 12),
      ),
      goal(
        'g3',
        projectId: 'p2',
        title: 'Outline',
        deadline: d(2026, 12, 20),
        status: GoalStatus.done,
      ),
      goal('g4', projectId: 'p3', title: 'Hidden', deadline: d(2026, 12, 30)),
    ],
    timeBlocks: [
      weekly('b1', days: {1, 3, 5}, start: '10:00', end: '11:00'),
    ],
    sessionMarks: [
      SessionMark(
        timeBlockId: 'b1',
        date: d(2026, 12, 7),
        attended: true,
        updatedAt: DateTime.utc(2026, 12, 7, 11),
      ),
    ],
    focusSessions: [
      FocusSession(
        id: 'f1',
        timeBlockId: 'b1',
        date: d(2026, 12, 14),
        startedAt: DateTime(2026, 12, 14, 10),
        plannedEnd: DateTime(2026, 12, 14, 11),
        endedAt: DateTime(2026, 12, 14, 10, 30),
        outcome: FocusOutcome.abandoned,
        createdAt: DateTime(2026, 12, 14, 10),
        updatedAt: DateTime(2026, 12, 14, 10, 30),
      ),
    ],
  ),
);

void main() {
  // b1 (Mon / Wed / Fri) from Mon 7 Dec to Fri 22 Jan: 7 weeks × 3.
  const needed = 21;

  Future<(ProviderContainer, FakeAnalytics)> pump(
    WidgetTester tester, {
    Size size = const Size(420, 2000),
    InMemoryProjectRepository? projects,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final analytics = FakeAnalytics();
    final container = await pumpHabitQuestApp(
      tester,
      repository: InMemoryHabitRepository(habits: [habit(id: 'h1')]),
      projectRepository: projects ?? seededRepo(),
      clock: clock,
      initialLocation: '/today',
      overrides: [
        notificationSchedulerProvider.overrideWithValue(
          FakeNotificationScheduler(),
        ),
        analyticsProvider.overrideWithValue(analytics),
        // No bad-day sheet over Today on app open.
        badDayQuietOverride(),
      ],
    );
    return (container, analytics);
  }

  testWidgets('Today: countdown, sessions done of needed and hours so far '
      'per active goal, soonest date first', (tester) async {
    final (container, _) = await pump(tester);
    final data = container.read(projectServiceProvider).data;
    expect(data.goal('g1'), isNotNull);

    expect(find.text('Toward the date'), findsOneWidget);
    expect(key('today-goal-progress-g1'), findsOneWidget);
    expect(key('today-goal-progress-g2'), findsOneWidget);
    expect(key('today-goal-progress-g3'), findsNothing); // done
    expect(key('today-goal-progress-g4'), findsNothing); // archived project
    expect(
      tester.getTopLeft(key('today-goal-progress-g1')).dy,
      lessThan(tester.getTopLeft(key('today-goal-progress-g2')).dy),
    );

    expect(tester.widget<Text>(key('today-countdown-g1')).data, '37 days left');
    // Mon 7 Dec attended (1 h, marked) + a 30-minute focus on 14 Dec.
    expect(
      tester.widget<Text>(key('today-progress-line-g1')).data,
      '1 of $needed sessions done · 1.5 hours so far',
    );
    // No hours yet: no "so far" part.
    expect(
      tester.widget<Text>(key('today-progress-line-g2')).data,
      'No sessions planned before the date',
    );
    // Calm copy: no streak language.
    expect(find.textContaining('streak'), findsNothing);
    expect(find.textContaining('Streak'), findsNothing);
  });

  testWidgets('the progress line updates when a block is marked attended', (
    tester,
  ) async {
    final (container, _) = await pump(tester);
    await container
        .read(projectServiceProvider)
        .setSessionAttended('b1', d(2026, 12, 9), true);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(key('today-progress-line-g1')).data,
      '2 of $needed sessions done · 2.5 hours so far',
    );
  });

  testWidgets('tapping a goal opens its screen: progress_view_opened '
      '{where: today}', (tester) async {
    final (_, analytics) = await pump(tester);
    expect(analytics.names, isNot(contains('progress_view_opened')));
    await tester.tap(key('today-goal-progress-g1'));
    await tester.pumpAndSettle();
    expect(find.byType(GoalEditorScreen), findsOneWidget);
    expect(key('goal-progress-g1'), findsOneWidget);
    expect(analytics.last(AnalyticsEvents.progressViewOpened), {
      'where': 'today',
    });
    expect(
      analytics.names.where((n) => n == 'progress_view_opened'),
      hasLength(1),
    );
  });

  testWidgets('fits a small phone (320×568)', (tester) async {
    await pump(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
  });

  group('goal screen', () {
    testWidgets('shows the countdown, the progress line and the hours bank; '
        'progress_view_opened {where: goal}', (tester) async {
      final analytics = FakeAnalytics();
      await tester.pumpWidget(
        wrapForTest(
          const GoalEditorScreen(projectId: 'p1', goalId: 'g1'),
          projectRepository: seededRepo(),
          clock: clock,
          overrides: [analyticsProvider.overrideWithValue(analytics)],
        ),
      );
      await tester.pumpAndSettle();
      expect(key('goal-progress-g1'), findsOneWidget);
      expect(
        tester.widget<Text>(key('goal-progress-countdown')).data,
        '37 days left',
      );
      expect(
        tester.widget<Text>(key('goal-progress-sessions')).data,
        '1 of $needed sessions done',
      );
      expect(
        tester.widget<Text>(key('goal-progress-hours')).data,
        '1.5 hours toward Exam',
      );
      expect(analytics.log, ['progress_view_opened {where: goal}']);
    });

    testWidgets('opened from the widget: {where: widget_tap}; dark theme', (
      tester,
    ) async {
      final analytics = FakeAnalytics();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            analyticsProvider.overrideWithValue(analytics),
            projectRepositoryProvider.overrideWithValue(seededRepo()),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: const GoalEditorScreen(
              projectId: 'p1',
              goalId: 'g1',
              openedFrom: 'widget',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(key('goal-progress-g1'), findsOneWidget);
      expect(analytics.log, ['progress_view_opened {where: widget_tap}']);
    });

    testWidgets('a new goal has no progress card and sends nothing', (
      tester,
    ) async {
      final analytics = FakeAnalytics();
      await tester.pumpWidget(
        wrapForTest(
          const GoalEditorScreen(projectId: 'p1'),
          projectRepository: seededRepo(),
          clock: clock,
          overrides: [analyticsProvider.overrideWithValue(analytics)],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('goal-progress-countdown')),
        findsNothing,
      );
      expect(analytics.names, isEmpty);
    });
  });
}
