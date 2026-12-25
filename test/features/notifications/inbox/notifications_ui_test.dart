import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_events.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/core/router/app_router.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/notifications/inbox/notification_entry.dart';
import 'package:habit_quest/features/notifications/inbox/notification_inbox_providers.dart';
import 'package:habit_quest/features/notifications/inbox/notification_inbox_store.dart';
import 'package:habit_quest/features/notifications/inbox/recording_notification_scheduler.dart';
import 'package:habit_quest/features/notifications/notification_taps.dart';
import 'package:habit_quest/features/notifications/notifications_providers.dart';
import 'package:habit_quest/features/notifications/reminder_request.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';
import 'package:habit_quest/features/projects/data/missed_block_prompt_store.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';

import '../../../helpers/test_app.dart';
import '../../focus/focus_test_helpers.dart';

/// focusSeed(): project p1 with block b1 (weekdays 10:00–11:00) and b2
/// (14:00–14:30). The clock is Tuesday 6 Jan 2026, 10:20: b1 is on now.
void main() {
  final tue = DateTime(2026, 1, 6);
  late FakeClock clock;
  late InMemoryProjectRepository repo;
  late NotificationInboxStore store;
  late FakeNotificationScheduler platform;
  late FakeAnalytics analytics;

  setUp(() {
    clock = FakeClock(DateTime(2026, 1, 6, 10, 20));
    repo = InMemoryProjectRepository(seed: focusSeed());
    store = NotificationInboxStore(MemoryStringStore());
    platform = FakeNotificationScheduler();
    analytics = FakeAnalytics();
  });

  Finder key(String k) => find.byKey(ValueKey(k));

  String startPayload(String block, ProjectReminderKind kind, String at) =>
      ProjectPayload(
        projectId: 'p1',
        timeBlockId: block,
        date: tue,
        kind: kind,
        blockStart: DateTime.parse('2026-01-06 $at'),
      ).encode();

  NotificationEntry entry(
    int id,
    String payload,
    DateTime at, {
    String title = 'Title',
    bool read = false,
  }) => NotificationEntry(
    notificationId: id,
    payload: payload,
    title: title,
    body: 'Body $id',
    firedAt: at,
    read: read,
  );

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    FeatureFlags flags = const FeatureFlags(focusTimer: true),
    List<Override> extra = const [],
  }) => pumpHabitQuestApp(
    tester,
    initialLocation: '/today',
    projectRepository: repo,
    clock: clock.call,
    overrides: [
      featureFlagsProvider.overrideWithValue(flags),
      analyticsProvider.overrideWithValue(analytics),
      notificationInboxStoreProvider.overrideWithValue(store),
      notificationSchedulerProvider.overrideWith(
        (ref) => RecordingNotificationScheduler(
          inner: platform,
          store: store,
          now: clock.call,
        ),
      ),
      badDayQuietOverride(),
      ...extra,
    ],
  );

  group('Today bell', () {
    testWidgets('a dot while something is unread; opening the list reads all', (
      tester,
    ) async {
      await store.putEntry(
        entry(1, 'h1', DateTime(2026, 1, 6, 8)),
        now: clock(),
      );
      await store.putEntry(
        entry(2, 'h2', DateTime(2026, 1, 6, 9)),
        now: clock(),
      );
      await pump(tester);

      final badge = tester.widget<Badge>(key('notifications-unread-dot'));
      expect(badge.isLabelVisible, isTrue);
      expect(find.bySemanticsLabel('Notifications, 2 unread'), findsOneWidget);

      await tester.tap(key('notifications-bell'));
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsWidgets);
      expect(store.unreadCount, 0);
      expect(analytics.last(AnalyticsEvents.notificationsListOpened), {
        'unread': 2,
        'total': 2,
      });

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester.widget<Badge>(key('notifications-unread-dot')).isLabelVisible,
        isFalse,
      );
      expect(find.bySemanticsLabel('Notifications'), findsWidgets);
    });
  });

  group('notifications list', () {
    testWidgets('newest first, grouped by day, stale rows muted, clear all', (
      tester,
    ) async {
      // Still active: b1 runs until 11:00.
      await store.putEntry(
        entry(
          1,
          startPayload('b1', ProjectReminderKind.start, '10:00'),
          DateTime(2026, 1, 6, 10),
          title: 'Writing starts now',
        ),
        now: clock(),
      );
      // Stale: a habit reminder of yesterday.
      await store.putEntry(
        entry(2, 'h1', DateTime(2026, 1, 5, 8), title: 'Time for a walk'),
        now: clock(),
      );
      // Stale: the test reminder.
      await store.putEntry(
        entry(3, 'reminder_test', DateTime(2026, 1, 6, 9), title: 'Test'),
        now: clock(),
      );
      await pump(tester);
      await tester.tap(key('notifications-bell'));
      await tester.pumpAndSettle();

      expect(find.text('Today'), findsWidgets);
      expect(find.text('Yesterday'), findsOneWidget);
      final writing = tester.getTopLeft(find.text('Writing starts now')).dy;
      final test = tester.getTopLeft(find.text('Test')).dy;
      final walk = tester.getTopLeft(find.text('Time for a walk')).dy;
      expect(writing < test && test < walk, isTrue);
      // Two stale rows, the active one is not.
      expect(key('notification-stale'), findsNWidgets(2));
      expect(
        find.descendant(
          of: key('notification-${store.entries.value.first.key}'),
          matching: key('notification-stale'),
        ),
        findsNothing,
      );
      // Unread at open: a "New" dot on each row while the screen is open.
      expect(key('notification-new-dot'), findsNWidgets(3));

      await tester.tap(key('notifications-clear'));
      await tester.pumpAndSettle();
      await tester.tap(key('notifications-clear-confirm'));
      await tester.pumpAndSettle();
      expect(key('notifications-empty'), findsOneWidget);
      expect(store.entries.value, isEmpty);
    });

    testWidgets('tapping a still-active row does what the notification does', (
      tester,
    ) async {
      await store.putEntry(
        entry(
          1,
          startPayload('b1', ProjectReminderKind.start, '10:00'),
          DateTime(2026, 1, 6, 10),
          title: 'Writing starts now',
        ),
        now: clock(),
      );
      final c = await pump(tester);
      await tester.tap(key('notifications-bell'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Writing starts now'));
      await tester.pumpAndSettle();
      final location = c
          .read(routerProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .toString();
      expect(location, startsWith('/focus/start'));
    });

    testWidgets('dark theme and a small phone render without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320 * 2, 568 * 2);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await store.putEntry(
        entry(
          1,
          'h1',
          DateTime(2026, 1, 6, 8),
          title: 'A rather long reminder title that needs to wrap nicely',
        ),
        now: clock(),
      );
      await pump(tester);
      await tester.tap(key('notifications-bell'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(key('notifications-list'), findsOneWidget);
    });
  });

  group('missed notifications on open / resume', () {
    Future<void> scheduleMorning(ProviderContainer c) async {
      clock.now = DateTime(2026, 1, 6, 7);
      await c.read(notificationSchedulerProvider).schedule([
        ReminderRequest(
          id: 11,
          habitId: 'h-gone',
          slot: 0,
          title: 'Time for a walk',
          body: 'b',
          repeat: ReminderRepeat.once,
          firstFire: DateTime(2026, 1, 6, 8),
        ),
        ReminderRequest(
          id: 12,
          habitId: startPayload('b1', ProjectReminderKind.lead, '10:00'),
          slot: 0,
          title: 'Writing in 15 minutes',
          body: 'b',
          repeat: ReminderRepeat.once,
          firstFire: DateTime(2026, 1, 6, 9, 45),
        ),
        ReminderRequest(
          id: 13,
          habitId: startPayload('b1', ProjectReminderKind.start, '10:00'),
          slot: 0,
          title: 'Writing starts now',
          body: 'b',
          repeat: ReminderRepeat.once,
          firstFire: DateTime(2026, 1, 6, 10),
        ),
      ]);
      clock.now = DateTime(2026, 1, 6, 10, 20);
    }

    testWidgets('one calm banner for the latest still-relevant one; the rest '
        'go to the list; tapping it counts as reminder_opened', (tester) async {
      final c = await pump(tester);
      await scheduleMorning(c);
      await c.read(notificationInboxProvider).reconcile();
      await tester.pumpAndSettle();

      expect(find.byType(MaterialBanner), findsOneWidget);
      expect(
        find.descendant(
          of: key('missed-banner'),
          matching: find.text('Writing starts now'),
        ),
        findsOneWidget,
      );
      expect(find.text('Writing in 15 minutes'), findsNothing);
      expect(store.entries.value, hasLength(3));
      // Cleared from the shade: no burst from the OS either.
      expect(platform.pending, isEmpty);

      await tester.tap(key('missed-banner-open'));
      await tester.pumpAndSettle();
      expect(find.byType(MaterialBanner), findsNothing);
      final props = analytics.last(AnalyticsEvents.reminderOpened)!;
      expect(props['kind'], 'start');
      expect(props['action'], 'tap');
      expect(props['minutes_from_block_start'], 20);
      final opened = store.entries.value.firstWhere(
        (e) => e.notificationId == 13,
      );
      expect(opened.read, isTrue);
    });

    testWidgets('nothing relevant: no banner, everything listed', (
      tester,
    ) async {
      final c = await pump(tester);
      await scheduleMorning(c);
      clock.now = DateTime(2026, 1, 6, 11, 30); // b1 ended
      await c.read(notificationInboxProvider).reconcile();
      await tester.pumpAndSettle();
      expect(find.byType(MaterialBanner), findsNothing);
      expect(store.entries.value, hasLength(3));
      expect(
        tester.widget<Badge>(key('notifications-unread-dot')).isLabelVisible,
        isTrue,
      );
    });

    testWidgets('waits for the missed-block sheet: never two at once', (
      tester,
    ) async {
      // Monday's b1 and b2 slipped by: the "plans change" sheet comes first.
      final c = await pump(
        tester,
        flags: const FeatureFlags(focusTimer: true, missedBlock: true),
        extra: [
          missedBlockPromptStoreProvider.overrideWithValue(
            MissedBlockPromptStore(MemoryStringStore({'b2|2026-01-05': '1'})),
          ),
        ],
      );
      expect(key('missed-block-sheet'), findsOneWidget);
      await scheduleMorning(c);
      await c.read(notificationInboxProvider).reconcile();
      await tester.pumpAndSettle();
      expect(find.byType(MaterialBanner), findsNothing);

      // Close the sheet without a choice: then (and only then) the banner.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(key('missed-block-sheet'), findsNothing);
      expect(find.byType(MaterialBanner), findsOneWidget);
    });
  });

  test('a tap through the hub lists the notification as read', () async {
    final container = ProviderContainer(
      overrides: [
        notificationInboxStoreProvider.overrideWithValue(store),
        notificationSchedulerProvider.overrideWithValue(platform),
        analyticsProvider.overrideWithValue(analytics),
        projectRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final inbox = container.read(notificationInboxProvider);
    container
        .read(notificationTapsProvider)
        .add(const NotificationTap(payload: 'h1', id: 5));
    await inbox.idle;
    expect(store.entries.value.single.read, isTrue);
  });
}
