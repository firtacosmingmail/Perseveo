import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_events.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_check_providers.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_check_store.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_health.dart';
import 'package:habit_quest/features/notifications/reminder_check/reminder_recheck.dart';
import 'package:habit_quest/features/notifications/reminder_request.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/models/clock_time.dart';
import 'package:habit_quest/features/projects/models/project.dart';
import 'package:habit_quest/features/projects/models/time_block.dart';
import 'package:habit_quest/features/projects/notifications/project_notification_planner.dart';
import 'package:habit_quest/features/projects/notifications/project_notification_settings.dart';
import 'package:habit_quest/features/projects/notifications/project_notifications_providers.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';

void main() {
  final setup = DateTime(2026, 12, 1, 9);
  late DateTime now;
  late FakeNotificationScheduler scheduler;
  late FakeReminderHealth probe;
  late FakeAnalytics analytics;
  late ReminderCheckStore store;
  late InMemoryProjectRepository repo;
  late ProviderContainer c;

  DateTime day(int n, [int hour = 9]) =>
      DateTime(setup.year, setup.month, setup.day + n, hour);

  ReminderCheckNotifier notifier() => c.read(reminderCheckProvider.notifier);
  RecheckState state() => c.read(reminderCheckProvider);

  /// Schedules what the Projects controller would have scheduled now.
  Future<void> scheduleProjectReminders() async {
    final planned = planProjectNotifications(
      repo.getData(),
      now: now,
      settings: const ProjectNotificationSettings(),
    );
    expect(planned, isNotEmpty);
    await scheduler.schedule([for (final n in planned) n.toRequest()]);
  }

  setUp(() {
    now = setup;
    scheduler = FakeNotificationScheduler(exactAlarmsAllowed: true);
    probe = FakeReminderHealth(enabled: true, ignoringBattery: true);
    analytics = FakeAnalytics();
    store = ReminderCheckStore(MemoryStringStore());
    final created = DateTime.utc(2026, 11, 1);
    repo = InMemoryProjectRepository(
      seed: ProjectRecords(
        projects: [Project(id: 'p', name: 'Novel', createdAt: created)],
        timeBlocks: [
          TimeBlock(
            id: 'b',
            projectId: 'p',
            startTime: const ClockTime(19, 0),
            endTime: const ClockTime(20, 0),
            recurrence: WeeklyRecurrence({1, 2, 3, 4, 5, 6, 7}),
            createdAt: created,
          ),
        ],
      ),
    );
    c = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        projectNotificationSchedulerProvider.overrideWithValue(scheduler),
        reminderHealthProvider.overrideWithValue(probe),
        reminderCheckStoreProvider.overrideWithValue(store),
        reminderAnalyticsPlatformProvider.overrideWithValue('android'),
        analyticsProvider.overrideWithValue(analytics),
        projectRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(c.dispose);
  });

  test('sendTest schedules one test reminder a few seconds out', () async {
    await notifier().sendTest();
    await notifier().sendTest();
    final r = scheduler.pending[kReminderTestNotificationId]!;
    expect(r.repeat, ReminderRepeat.once);
    expect(r.firstFire, setup.add(kReminderTestDelay));
    expect(r.habitId, kReminderTestPayload);
    expect(scheduler.pending, hasLength(1));
  });

  test('test answers are recorded by platform and source', () async {
    await notifier().recordTest(
      ReminderTestResult.failed,
      ReminderTestSource.setup,
    );
    await notifier().recordTest(
      ReminderTestResult.passed,
      ReminderTestSource.setup,
    );
    await notifier().recordTest(
      ReminderTestResult.skipped,
      ReminderTestSource.settings,
    );
    expect(analytics.log, [
      'reminder_test_failed {platform: android, source: setup}',
      'reminder_test_passed {platform: android, source: setup}',
      'reminder_test_skipped {platform: android, source: settings}',
    ]);
    // Skipped from Settings: no setup, so no re-check later.
    expect(state().setupAt, isNull);
  });

  test(
    'a test from Settings counts as the setup of an existing user',
    () async {
      await notifier().recordTest(
        ReminderTestResult.passed,
        ReminderTestSource.settings,
      );
      expect(state().setupAt, setup);
      expect(store.recheck.setupAt, setup);
    },
  );

  test('nothing happens before day 10', () async {
    await notifier().markSetup();
    probe.enabled = false;
    now = day(9);
    await notifier().runIfDue();
    expect(state().phase, RecheckPhase.waiting);
    expect(analytics.events, isEmpty);
  });

  test('all well on day 10: finished quietly', () async {
    await notifier().markSetup();
    now = day(10);
    await scheduleProjectReminders();
    probe.shown = 1; // A reminder sits in the notification tray.
    probe.ignoringBattery = false; // Harmless with a delivery seen.
    await notifier().runIfDue();
    expect(state().phase, RecheckPhase.done);
    expect(store.lastDeliveredAt, day(10));
    expect(analytics.events, isEmpty);
  });

  test('notifications turned off: one warning, shown again once if still '
      'off three days after the dismissal', () async {
    await notifier().markSetup();
    await scheduleProjectReminders();
    probe.enabled = false;
    now = day(12);
    await notifier().runIfDue();
    expect(state().showWarning, isTrue);
    expect(state().issues, [ReminderIssue.notificationsOff]);
    expect(analytics.log, [
      'reminder_recheck_warning_shown '
          '{platform: android, issue: notifications_off, shows: 1}',
    ]);

    // Every start while shown re-checks, but never re-sends the event.
    await notifier().runIfDue(checkPending: false);
    expect(analytics.events, hasLength(1));

    await notifier().dismiss();
    expect(state().showWarning, isFalse);
    now = day(14);
    await notifier().runIfDue();
    expect(state().showWarning, isFalse);

    now = day(15);
    await notifier().runIfDue();
    expect(state().showWarning, isTrue);
    expect(state().shows, 2);
    expect(analytics.last('reminder_recheck_warning_shown')!['shows'], 2);

    await notifier().dismiss();
    now = day(40);
    await notifier().runIfDue();
    expect(state().phase, RecheckPhase.done);
    expect(analytics.events, hasLength(2));
  });

  test('fixed in the system settings: the warning goes away', () async {
    await notifier().markSetup();
    await scheduleProjectReminders();
    scheduler.exactAlarmsAllowed = false;
    now = day(10);
    await notifier().runIfDue();
    expect(state().issues, [ReminderIssue.exactAlarmsOff]);

    scheduler.exactAlarmsAllowed = true;
    await notifier().runIfDue(checkPending: false);
    expect(state().phase, RecheckPhase.done);
  });

  test('reminders the phone cleared are noticed', () async {
    await notifier().markSetup();
    now = day(11);
    // Planned, but nothing pending (e.g. a force stop cleared the alarms).
    await notifier().runIfDue();
    expect(state().issues, [ReminderIssue.notScheduled]);
  });

  test('battery optimisation without any delivery seen', () async {
    await notifier().markSetup();
    await scheduleProjectReminders();
    probe.ignoringBattery = false;
    now = day(10);
    await notifier().runIfDue();
    expect(state().issues, [ReminderIssue.batteryOptimised]);
  });

  test('state survives a restart (store)', () async {
    await notifier().markSetup();
    probe.enabled = false;
    now = day(10);
    await notifier().runIfDue();
    final again = ProviderContainer(
      overrides: [reminderCheckStoreProvider.overrideWithValue(store)],
    );
    addTearDown(again.dispose);
    expect(again.read(reminderCheckProvider).showWarning, isTrue);
  });
}
