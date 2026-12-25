import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_events.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/notifications/notifications_providers.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/onboarding/models/goal_profile.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/domain/bad_day.dart';
import 'package:habit_quest/features/projects/domain/goal_progress.dart';
import 'package:habit_quest/features/projects/models/plan_prompt.dart';
import 'package:habit_quest/features/projects/models/session_override.dart';
import 'package:habit_quest/features/projects/models/time_block.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';
import 'package:habit_quest/features/projects/ui/bad_day_sheets.dart';

import '../focus/focus_test_helpers.dart';
import 'helpers.dart';

/// Project p1 "Thesis", block b1 Mon/Wed/Fri 19:00–19:45 since Thu 1 Jan
/// 2026, goal g1 (created 1 Jan, due 30 Jan). Wed 7 was let go and Fri 9
/// slipped by; the clock is Sat 10 Jan, noon.
void main() {
  DateTime d(int day) => DateTime(2026, 1, day);
  final stamp = DateTime.utc(2026, 1, 1);
  late FakeClock clock;
  late InMemoryProjectRepository repo;
  late FakeAnalytics analytics;
  final g = goal('g1', title: 'Finish the thesis', deadline: d(30));

  GoalProfile profile({bool empty = false}) => GoalProfile(
    id: 'gp1',
    goalId: 'g1',
    obstacles: empty ? const [] : const ['tired'],
    obstacleNote: empty ? null : 'Evenings are hard',
    helps: empty ? const [] : const ['shorter_blocks'],
    createdAt: stamp,
  );

  void seed({GoalProfile? withProfile}) {
    repo = InMemoryProjectRepository(
      seed: ProjectRecords(
        projects: [project('p1', name: 'Thesis')],
        goals: [g],
        timeBlocks: [
          weekly('b1', days: {1, 3, 5}, start: '19:00', end: '19:45'),
        ],
        sessionOverrides: [
          SessionOverride(
            timeBlockId: 'b1',
            date: d(7),
            kind: SessionOverrideKind.skipped,
            updatedAt: stamp,
          ),
        ],
        goalProfiles: [?withProfile],
      ),
    );
  }

  setUp(() {
    clock = FakeClock(DateTime(2026, 1, 10, 12));
    analytics = FakeAnalytics();
    seed(withProfile: profile());
  });

  Finder key(String k) => find.byKey(ValueKey(k));

  String allText(WidgetTester tester) => [
    for (final t in tester.widgetList<Text>(find.byType(Text)))
      t.data ?? t.textSpan?.toPlainText() ?? '',
  ].join(' | ').toLowerCase();

  void expectCalm(WidgetTester tester) {
    final text = allText(tester);
    for (final word in ['missed', 'miss ', 'fail', 'streak']) {
      expect(text, isNot(contains(word)), reason: word);
    }
  }

  /// A plain screen with an "open" button running [open]; returns the
  /// container.
  Future<ProviderContainer> pump(
    WidgetTester tester,
    Future<void> Function(BuildContext context, WidgetRef ref) open, {
    ThemeData? theme,
  }) async {
    final container = ProviderContainer(
      overrides: [
        analyticsProvider.overrideWithValue(analytics),
        projectRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(clock.call),
        featureFlagsProvider.overrideWithValue(FeatureFlags.all),
        notificationSchedulerProvider.overrideWithValue(
          FakeNotificationScheduler(),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => open(context, ref),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return container;
  }

  Future<ProviderContainer> pumpShrink(
    WidgetTester tester, {
    ShrinkSource source = ShrinkSource.afterSkips,
    ThemeData? theme,
  }) => pump(
    tester,
    (context, ref) => showShrinkPlanSheet(
      context,
      ref,
      projectId: 'p1',
      timeBlockId: 'b1',
      source: source,
    ),
    theme: theme,
  );

  group('make the plan lighter', () {
    testWidgets('shorter sessions from tomorrow, calm copy, analytics', (
      tester,
    ) async {
      await pumpShrink(tester);
      expect(key('shrink-sheet'), findsOneWidget);
      expect(find.textContaining('The last two Thesis sessions'), findsOne);
      expect(
        find.text('From tomorrow: Mon, Wed, Fri · 19:00–19:30'),
        findsOneWidget,
      );
      expectCalm(tester);
      expect(analytics.log, ['shrink_offered {source: after_skips}']);
      final needed = goalSessionProgress(g, repo.getData()).needed;

      await tester.tap(key('shrink-apply'));
      await tester.pumpAndSettle();
      expect(key('shrink-sheet'), findsNothing);
      expect(find.textContaining('Plan updated'), findsOneWidget);
      final blocks = repo.getData().timeBlocksOf('p1');
      expect(blocks, hasLength(2));
      expect(blocks.first.endDate, d(10));
      expect('${blocks.last.endTime}', '19:30');
      expect(blocks.last.startDate, d(11));
      expect(goalSessionProgress(g, repo.getData()).needed, needed);
      expect(analytics.last(AnalyticsEvents.shrinkAccepted), {
        'kind': 'shorter',
      });
    });

    testWidgets('fewer days: keep Mon and Wed', (tester) async {
      await pumpShrink(tester, source: ShrinkSource.checkIn);
      await tester.tap(find.text('Fewer days'));
      await tester.pumpAndSettle();
      expect(key('shrink-day-5'), findsOneWidget);
      expect(
        find.text('From tomorrow: Mon, Wed · 19:00–19:45'),
        findsOneWidget,
      );
      final before = goalSessionProgress(g, repo.getData()).needed;
      await tester.tap(key('shrink-apply'));
      await tester.pumpAndSettle();
      final lighter = repo.getData().timeBlocksOf('p1').last;
      expect(lighter.recurrence, WeeklyRecurrence({1, 3}));
      // Fri 16, 23 and 30 are no longer needed.
      expect(goalSessionProgress(g, repo.getData()).needed, before - 3);
      expect(analytics.log, [
        'shrink_offered {source: check_in}',
        'shrink_accepted {kind: fewer}',
      ]);
    });

    testWidgets('keeping all days cannot be applied', (tester) async {
      await pumpShrink(tester);
      await tester.tap(find.text('Fewer days'));
      await tester.pumpAndSettle();
      await tester.tap(key('shrink-day-5'));
      await tester.pumpAndSettle();
      final apply = tester.widget<FilledButton>(key('shrink-apply'));
      expect(apply.onPressed, isNull);
    });

    testWidgets('"Keep my plan" changes nothing', (tester) async {
      await pumpShrink(tester);
      await tester.tap(key('shrink-keep'));
      await tester.pumpAndSettle();
      expect(key('shrink-sheet'), findsNothing);
      expect(repo.getData().timeBlocksOf('p1'), hasLength(1));
      expect(analytics.names, ['shrink_offered']);
    });

    testWidgets('fits a small phone in dark mode', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpShrink(tester, theme: ThemeData.dark());
      await tester.tap(find.text('Fewer days'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.dragUntilVisible(
        key('shrink-apply'),
        key('shrink-sheet'),
        const Offset(0, -100),
      );
      expect(key('shrink-apply'), findsOneWidget);
    });
  });

  group('two-week check-in', () {
    testWidgets('quotes the setup answers; "Make it lighter" opens the '
        'lighter-plan sheet', (tester) async {
      await pump(
        tester,
        (context, ref) => showCheckInSheet(context, ref, goal: g),
      );
      expect(key('checkin-sheet'), findsOneWidget);
      expect(
        find.text('Two weeks in. Want to make this lighter or keep going?'),
        findsOneWidget,
      );
      expect(
        find.text('What gets in the way: “Too tired after the day”'),
        findsOne,
      );
      expect(find.text('In your words: “Evenings are hard”'), findsOne);
      expect(find.text('What would help: “Shorter sessions”'), findsOne);
      expectCalm(tester);

      await tester.tap(key('checkin-lighter'));
      await tester.pumpAndSettle();
      expect(key('checkin-sheet'), findsNothing);
      expect(key('shrink-sheet'), findsOneWidget);
      expect(analytics.log, [
        'checkin_answered {choice: lighter}',
        'shrink_offered {source: check_in}',
      ]);
    });

    testWidgets('"Keep going" closes it; a neutral line without answers', (
      tester,
    ) async {
      seed(withProfile: profile(empty: true));
      await pump(
        tester,
        (context, ref) => showCheckInSheet(context, ref, goal: g),
      );
      expect(key('checkin-neutral'), findsOneWidget);
      expect(key('checkin-quote'), findsNothing);
      await tester.tap(key('checkin-keep-going'));
      await tester.pumpAndSettle();
      expect(key('checkin-sheet'), findsNothing);
      expect(key('shrink-sheet'), findsNothing);
      expect(analytics.log, ['checkin_answered {choice: keep_going}']);
    });
  });

  group('fresh start', () {
    final monday = FreshStartOffer(
      boundary: FreshStartBoundary.monday,
      id: 'monday|2026-01-12',
    );

    testWidgets('"Start fresh" remembers the day; nothing is deleted', (
      tester,
    ) async {
      clock.now = DateTime(2026, 1, 12, 8);
      final container = await pump(
        tester,
        (context, _) => showFreshStartSheet(context, offer: monday),
      );
      expect(find.text('New week, fresh start'), findsOneWidget);
      expectCalm(tester);
      await tester.tap(key('fresh-start-take'));
      await tester.pumpAndSettle();
      expect(key('fresh-start-sheet'), findsNothing);
      expect(container.read(freshStartProvider), d(12));
      expect(container.read(badDayStoreProvider).freshStart, d(12));
      // A synced fact, so the other devices hide the same sessions.
      expect(
        repo.getPlanPromptRecord(PlanPrompt.idFor('fresh_start|2026-01-12'))!
            .freshStartOn,
        d(12),
      );
      expect(repo.getData().sessionOverrides, hasLength(1));
      expect(analytics.log, ['fresh_start_taken {boundary: monday}']);
    });

    testWidgets('"Not now" changes nothing', (tester) async {
      final container = await pump(
        tester,
        (context, _) => showFreshStartSheet(context, offer: monday),
      );
      await tester.tap(key('fresh-start-not-now'));
      await tester.pumpAndSettle();
      expect(container.read(freshStartProvider), isNull);
      expect(analytics.events, isEmpty);
    });
  });

  group('on app open (offerBadDayKit)', () {
    testWidgets('two in a row: the lighter-plan offer, only once', (
      tester,
    ) async {
      final container = await pump(tester, offerBadDayKit);
      expect(key('shrink-sheet'), findsOneWidget);
      expect(
        // The run starts with Fri 2 (Fri 2, Mon 5, Wed 7, Fri 9).
        container.read(badDayStoreProvider).wasShown('shrink|p1|b1|2026-01-02'),
        isTrue,
      );
      expect(
        repo
            .getPlanPromptRecord(PlanPrompt.idFor('shrink|p1|b1|2026-01-02'))!
            .projectId,
        'p1',
      );
      await tester.tap(key('shrink-keep'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(key('shrink-sheet'), findsNothing);
      expect(analytics.names, ['shrink_offered']);
    });

    testWidgets('day 10 to 14: the check-in, once', (tester) async {
      // Wed 7 became "10 minutes" (kept): only Fri 9 is left, no run of two.
      await repo.save(
        ProjectRecords(
          sessionOverrides: [
            SessionOverride(
              timeBlockId: 'b1',
              date: d(7),
              kind: SessionOverrideKind.shrunk,
              updatedAt: DateTime.utc(2026, 1, 2),
            ),
          ],
        ),
      );
      clock.now = DateTime(2026, 1, 11, 9); // Sunday, day 10
      await pump(tester, offerBadDayKit);
      expect(key('checkin-sheet'), findsOneWidget);
      // Remembered as a synced record before the sheet opens.
      final shown = repo.getPlanPromptRecord(PlanPrompt.idFor('checkin|g1'))!;
      expect((shown.kind, shown.goalId, shown.choice),
          (PlanPromptKind.checkin, 'g1', null));
      await tester.tap(key('checkin-keep-going'));
      await tester.pumpAndSettle();
      // The answer travels with it.
      expect(
        repo.getPlanPromptRecord(PlanPrompt.idFor('checkin|g1'))!.choice,
        'keep_going',
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(key('checkin-sheet'), findsNothing);
    });
  });
}
