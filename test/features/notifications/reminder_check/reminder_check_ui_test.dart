import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/theme/app_theme.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/notifications/notifications_providers.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_check_providers.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_check_store.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_health.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_recheck.dart';
import 'package:habit_quest/features/notifications/reminder_check/ui/reminder_fix_guide.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/notifications/scheduler/notification_scheduler.dart';
import 'package:habit_quest/features/projects/notifications/project_notifications_providers.dart';

import '../../../helpers/test_app.dart';

final _now = DateTime(2026, 12, 14, 8);
DateTime _clock() => _now;

void main() {
  late ReminderCheckStore store;
  late FakeAnalytics analytics;
  late FakeReminderHealth probe;
  late FakeNotificationScheduler scheduler;

  setUp(() {
    store = ReminderCheckStore(MemoryStringStore());
    analytics = FakeAnalytics();
    probe = FakeReminderHealth();
    scheduler = FakeNotificationScheduler();
  });

  Future<ProviderContainer> pumpApp(
    WidgetTester tester,
    String location, {
    Size size = const Size(1080, 2400),
    NotificationScheduler? projectScheduler,
  }) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    return pumpHabitQuestApp(
      tester,
      initialLocation: location,
      clock: _clock,
      overrides: [
        reminderCheckStoreProvider.overrideWithValue(store),
        analyticsProvider.overrideWithValue(analytics),
        reminderHealthProvider.overrideWithValue(probe),
        reminderPlatformProvider.overrideWithValue(ReminderPlatform.android),
        reminderAnalyticsPlatformProvider.overrideWithValue('android'),
        projectNotificationSchedulerProvider.overrideWithValue(
          projectScheduler ?? scheduler,
        ),
        notificationSchedulerProvider.overrideWithValue(scheduler),
      ],
    );
  }

  Future<void> warning(List<ReminderIssue> issues) => store.saveRecheck(
    RecheckState.initial
        .withSetup(DateTime(2026, 12, 1))
        .afterCheck(issues, DateTime(2026, 12, 12)),
  );

  final warningCard = find.byKey(const ValueKey('today-reminder-warning'));

  group('Today warning', () {
    testWidgets('hidden while nothing was found', (tester) async {
      await pumpApp(tester, '/today');
      expect(find.byKey(const ValueKey('today-list')), findsOneWidget);
      expect(warningCard, findsNothing);
    });

    testWidgets('shown with the reason; dismissing hides it and waits for '
        'the next check', (tester) async {
      await warning(const [ReminderIssue.notificationsOff]);
      await pumpApp(tester, '/today');
      expect(warningCard, findsOneWidget);
      expect(find.text('Reminders may not be reaching you'), findsOneWidget);
      expect(
        find.text(reminderIssueMessage(ReminderIssue.notificationsOff)),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('today-reminder-warning-dismiss')),
      );
      await tester.pumpAndSettle();
      expect(warningCard, findsNothing);
      expect(store.recheck.phase, RecheckPhase.dismissed);
      expect(store.recheck.dismissedAt, _now);
    });

    testWidgets('"Fix it" opens the reminder check with what was found', (
      tester,
    ) async {
      await warning(const [ReminderIssue.batteryOptimised]);
      await pumpApp(tester, '/today');
      await tester.tap(
        find.byKey(const ValueKey('today-reminder-warning-fix')),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Reminders'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reminder-check-issues')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('reminder-test')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reminder-fix-battery')),
        findsOneWidget,
      );
    });

    for (final dark in [false, true]) {
      testWidgets('fits a small phone (${dark ? 'dark' : 'light'})', (
        tester,
      ) async {
        await warning(const [ReminderIssue.notScheduled]);
        tester.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await pumpApp(tester, '/today', size: const Size(960, 1700));
        expect(warningCard, findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Settings', () {
    testWidgets('"Check that reminders arrive" runs the same test', (
      tester,
    ) async {
      await pumpApp(tester, '/profile/settings');
      final tile = find.byKey(const ValueKey('settings-reminder-check'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Reminders'), findsOneWidget);
      // The guide is always there on this screen.
      expect(find.byKey(const ValueKey('reminder-fix-guide')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('reminder-test-send')));
      await tester.pumpAndSettle();
      expect(scheduler.pending.keys, [kReminderTestNotificationId]);
      await tester.tap(find.byKey(const ValueKey('reminder-test-got-it')));
      await tester.pumpAndSettle();
      expect(analytics.log, [
        'reminder_test_passed {platform: android, source: settings}',
      ]);
      // An existing user's re-check now counts from this test.
      expect(store.recheck.setupAt, _now);
    });

    testWidgets('hidden where reminders cannot be tested (web)', (
      tester,
    ) async {
      await pumpApp(
        tester,
        '/profile/settings',
        projectScheduler: const NoopNotificationScheduler(),
      );
      expect(find.text('Settings'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('settings-reminder-check')),
        findsNothing,
      );
      // Let the screen's start-up work finish before the tree goes away.
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('iOS guide: notification settings, Focus, Scheduled Summary', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reminderPlatformProvider.overrideWithValue(ReminderPlatform.ios),
          reminderHealthProvider.overrideWithValue(probe),
          projectNotificationSchedulerProvider.overrideWithValue(scheduler),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(child: ReminderFixGuide()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final k in [
      'reminder-fix-notifications',
      'reminder-fix-focus',
      'reminder-fix-summary',
    ]) {
      expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
    }
    expect(find.byKey(const ValueKey('reminder-fix-battery')), findsNothing);
    expect(find.textContaining('Allowed Apps'), findsOneWidget);
    await tester.tap(find.text('Open notification settings'));
    expect(probe.opened, ['notifications']);
  });
}
