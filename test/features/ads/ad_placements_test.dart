import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/config/env.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/core/router/app_router.dart';
import 'package:habit_quest/features/ads/ad_config.dart';
import 'package:habit_quest/features/ads/ad_placement.dart';
import 'package:habit_quest/features/ads/ad_slot.dart';
import 'package:habit_quest/features/entitlements/entitlements.dart';
import 'package:habit_quest/features/focus/focus_providers.dart';
import 'package:habit_quest/features/focus/ui/focus_screen.dart';
import 'package:habit_quest/features/notifications/notifications_providers.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/models/plan_task.dart';

import '../../helpers/fake_ad_service.dart';
import '../../helpers/test_app.dart';
import '../focus/focus_test_helpers.dart';
import '../projects/helpers.dart';

const _paid = Entitlements(
  plan: Plan.plus,
  maxActiveProjects: null,
  aiBreakdown: true,
  aiReview: true,
  showAds: false,
);

const _adsOff = AdConfig(enabled: false, ids: admobTestIds);

Finder key(String k) => find.byKey(ValueKey(k));
Finder fakeAd(AdPlacement p) => key('fake-ad-${p.name}');

/// focusSeed() plus goal `g1` in p1 with two plan tasks.
InMemoryProjectRepository seededRepo() {
  final seed = focusSeed();
  return InMemoryProjectRepository(
    seed: ProjectRecords(
      projects: seed.projects,
      timeBlocks: seed.timeBlocks,
      goals: [goal('g1', title: 'Draft', deadline: DateTime(2026, 2, 1))],
      planTasks: [
        PlanTask(
          id: 'k1',
          goalId: 'g1',
          title: 'Outline',
          createdAt: createdOn(2026, 1, 1),
        ),
        PlanTask(
          id: 'k2',
          goalId: 'g1',
          title: 'Chapter 1',
          position: 1,
          createdAt: createdOn(2026, 1, 1),
        ),
      ],
    ),
  );
}

void main() {
  late FakeClock clock;

  setUp(() => clock = FakeClock(focusMonday));

  Future<ProviderContainer> pump(
    WidgetTester tester,
    String location, {
    List<Override> extra = const [],
    Size size = const Size(420, 1600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = await pumpHabitQuestApp(
      tester,
      initialLocation: location,
      projectRepository: seededRepo(),
      clock: clock.call,
      overrides: [
        fakeAdsOverride(),
        featureFlagsProvider.overrideWithValue(FeatureFlags.releaseA),
        notificationSchedulerProvider.overrideWithValue(
          FakeNotificationScheduler(),
        ),
        focusLocalStoreProvider.overrideWithValue(focusLocalStore()),
        ...extra,
      ],
    );
    await tester.pumpAndSettle();
    return c;
  }

  group('weekView', () {
    testWidgets('one banner under the Week grid, clear of "Later"', (
      tester,
    ) async {
      await pump(tester, '/week');
      final ad = fakeAd(AdPlacement.weekView);
      expect(ad, findsOneWidget);
      expect(find.byType(AdFrame), findsOneWidget);
      // Outside the grid (never inside it, its headers or strips).
      expect(
        find.descendant(of: key('work-split-view'), matching: ad),
        findsNothing,
      );
      final later = tester.getRect(key('work-split-expand-later'));
      final frame = tester.getRect(
        find
            .descendant(
              of: find.byType(AdFrame),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(frame.top, greaterThan(later.bottom));
      expect(
        frame.top - later.bottom,
        greaterThanOrEqualTo(adGapAbove(AdPlacement.weekView)),
      );
      expect(
        frame.top,
        greaterThan(tester.getRect(key('work-split-view')).bottom - 1),
      );
    });

    testWidgets('the Month view has no ad', (tester) async {
      await pump(tester, '/week?view=month');
      expect(find.byType(AdSlot), findsNothing);
    });
  });

  group('goalDetails', () {
    testWidgets('one ad under the plan, apart from its task buttons', (
      tester,
    ) async {
      await pump(tester, '/projects/p1/goals/g1');
      final ad = fakeAd(AdPlacement.goalDetails);
      await tester.scrollUntilVisible(
        ad,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(ad, findsOneWidget);
      final lastTask = tester.getRect(key('plan-task-k2'));
      final frame = tester.getRect(
        find
            .descendant(
              of: find.byType(AdFrame),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        frame.top - lastTask.bottom,
        greaterThanOrEqualTo(adGapAbove(AdPlacement.goalDetails)),
      );
    });

    testWidgets('no ad on the new-goal wizard, the Projects list or a '
        'project', (tester) async {
      for (final location in [
        '/projects/p1/goals/new',
        '/projects',
        '/projects/p1',
      ]) {
        await pump(tester, location);
        expect(find.byType(AdSlot), findsNothing, reason: location);
      }
    });
  });

  group('focusDone', () {
    testWidgets('never while a session runs or is paused; on the Block done '
        'summary once it finished', (tester) async {
      await pump(tester, '/focus/start?block=b1&date=2026-01-05');
      expect(key('focus-label'), findsOneWidget);
      expect(find.byType(AdSlot), findsNothing);

      await tester.tap(key('focus-pause'));
      await tester.pumpAndSettle();
      expect(find.text('Paused'), findsOneWidget);
      expect(find.byType(AdSlot), findsNothing);

      await tester.tap(key('focus-resume'));
      await tester.pumpAndSettle();
      clock.advance(const Duration(minutes: 40));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(AdSlot), findsNothing);

      await tester.tap(key('focus-finish'));
      await tester.pumpAndSettle();
      expect(find.byType(BlockDoneSummary), findsOneWidget);
      final ad = fakeAd(AdPlacement.focusDone);
      expect(ad, findsOneWidget);
      // Well apart from the frequently tapped button.
      final back = tester.getRect(key('focus-back-today'));
      final frame = tester.getRect(
        find
            .descendant(
              of: find.byType(AdFrame),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        frame.top - back.bottom,
        greaterThanOrEqualTo(adGapAbove(AdPlacement.focusDone)),
      );
    });

    testWidgets('a stopped session gets no ad', (tester) async {
      await pump(tester, '/focus/start?block=b1&date=2026-01-05');
      await tester.tap(key('focus-stop'));
      await tester.pumpAndSettle();
      expect(key('focus-ended-abandoned'), findsOneWidget);
      expect(find.byType(AdSlot), findsNothing);
    });

    testWidgets('Back to Today leaves the summary for Today', (tester) async {
      final c = await pump(tester, '/focus/start?block=b1&date=2026-01-05');
      await tester.tap(key('focus-finish'));
      await tester.pumpAndSettle();
      await tester.tap(key('focus-back-today'));
      await tester.pumpAndSettle();
      expect(
        c.read(routerProvider).routerDelegate.currentConfiguration.uri.path,
        '/today',
      );
    });
  });

  group('never for paid accounts or with ADS_ENABLED=false', () {
    for (final (name, override) in [
      ('paid plan', entitlementsProvider.overrideWithValue(_paid)),
      ('ads disabled', adConfigProvider.overrideWithValue(_adsOff)),
    ]) {
      testWidgets('$name: no ad on Week, a goal, or Block done', (
        tester,
      ) async {
        await pump(tester, '/week', extra: [override]);
        expect(find.byType(AdFrame), findsNothing);

        await pump(tester, '/projects/p1/goals/g1', extra: [override]);
        expect(find.byType(AdFrame), findsNothing);

        await pump(
          tester,
          '/focus/start?block=b1&date=2026-01-05',
          extra: [override],
        );
        await tester.tap(key('focus-finish'));
        await tester.pumpAndSettle();
        expect(find.byType(BlockDoneSummary), findsOneWidget);
        expect(find.byType(AdFrame), findsNothing);
      });
    }
  });

  group('BlockDoneSummary', () {
    Future<void> pumpSummary(
      WidgetTester tester, {
      required int minutes,
      required bool attended,
      bool reachedEnd = false,
    }) => tester.pumpWidget(
      wrapForTest(
        BlockDoneSummary(
          minutes: minutes,
          attended: attended,
          reachedEnd: reachedEnd,
          label: 'Writing',
          action: FilledButton(
            key: const ValueKey('back'),
            onPressed: () {},
            child: const Text('Back to Today'),
          ),
        ),
        overrides: [fakeAdsOverride()],
      ),
    );

    testWidgets('attended, reached the end: Block done, minutes, Yes', (
      tester,
    ) async {
      await pumpSummary(tester, minutes: 60, attended: true, reachedEnd: true);
      expect(find.text('Block done'), findsOneWidget);
      expect(
        find.descendant(of: key('focus-done-minutes'), matching: find.text('60')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: key('focus-done-attended'),
          matching: find.text('Yes'),
        ),
        findsOneWidget,
      );
      expect(find.text('Back to Today'), findsOneWidget);
      expect(fakeAd(AdPlacement.focusDone), findsOneWidget);
    });

    testWidgets('short session: Saved, not attended', (tester) async {
      await pumpSummary(tester, minutes: 12, attended: false);
      expect(find.text('Saved'), findsOneWidget);
      expect(
        find.descendant(
          of: key('focus-done-attended'),
          matching: find.text('No'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('12 min on Writing. A short session still moves things along.'),
        findsOneWidget,
      );
    });
  });
}
