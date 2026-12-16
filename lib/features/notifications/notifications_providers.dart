import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics_providers.dart';
import '../../domain/providers.dart';
import '../analytics/analytics_consent.dart';
import '../focus/domain/focus_service.dart' show kFocusPayloadPrefix;
import 'notification_taps.dart';
import 'reminder_opened.dart';
import 'reminder_check/reminder_check_providers.dart';
import 'notifications_controller.dart';
import 'scheduler/mobile_notification_scheduler.dart';
import 'scheduler/notification_scheduler.dart';
import 'scheduler/web_notification_scheduler.dart';

/// Picks the scheduler for the current platform. Mobile taps go to [taps].
NotificationScheduler createPlatformScheduler({NotificationTapHub? taps}) {
  if (kIsWeb) return WebNotificationScheduler();
  return switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS => MobileNotificationScheduler(onTap: taps?.add),
    _ => const NoopNotificationScheduler(),
  };
}

/// Platform scheduler; override with `FakeNotificationScheduler` in tests.
final notificationSchedulerProvider = Provider<NotificationScheduler>(
  (ref) => createPlatformScheduler(taps: ref.watch(notificationTapsProvider)),
);

/// Notification taps from the platform scheduler, routed by
/// `NotificationsBootstrap` through `notificationTapLocation`. Every tap
/// (focus timer flag or not) is also counted as `reminder_opened`.
final notificationTapsProvider = Provider<NotificationTapHub>((ref) {
  final opened = ref.watch(reminderOpenedTrackerProvider);
  return NotificationTapHub(
    observer: (tap) {
      opened.onTap(tap);
      // A tapped habit or Projects reminder was delivered (week-2 re-check).
      final payload = tap.payload;
      if (payload == null ||
          payload.isEmpty ||
          payload == kReminderTestPayload ||
          payload.startsWith(kFocusPayloadPrefix)) {
        return;
      }
      ref
          .read(reminderCheckStoreProvider)
          .recordDelivered(ref.read(clockProvider)());
    },
  );
});

/// Sends `reminder_opened` (see [ReminderOpenedTracker]).
final reminderOpenedTrackerProvider = Provider<ReminderOpenedTracker>((ref) {
  final tracker = ReminderOpenedTracker(
    analytics: () => ref.read(analyticsProvider),
    platform: () => ref.read(reminderAnalyticsPlatformProvider),
    now: () => ref.read(clockProvider)(),
    mayEnableSoon: () {
      if (!ref.read(analyticsAvailableProvider)) return false;
      final consent = ref.read(analyticsConsentProvider);
      return switch (consent.choice) {
        AnalyticsChoice.granted => true,
        AnalyticsChoice.denied => false,
        null =>
          consent.region == ConsentRegion.pending ||
              consent.region == ConsentRegion.notRequired,
      };
    },
  );
  ref.onDispose(tracker.dispose);
  return tracker;
});

/// Android's exact-alarm permission: `true` / `false`, or `null` where it
/// does not apply (iOS, web, tests with a fake scheduler). Invalidate it to
/// re-check (Settings does on resume).
final exactAlarmsAllowedProvider = FutureProvider<bool?>((ref) async {
  final scheduler = ref.watch(notificationSchedulerProvider);
  if (scheduler is! ExactAlarmAccess) return null;
  return (scheduler as ExactAlarmAccess).canScheduleExactAlarms();
});

/// The reminder controller. Not started until [NotificationsController.start]
/// is called (see `NotificationsBootstrap`).
final notificationsControllerProvider = Provider<NotificationsController>((
  ref,
) {
  final service = ref.watch(habitServiceProvider);
  final controller = NotificationsController(
    scheduler: ref.watch(notificationSchedulerProvider),
    habits: service.repository.getHabits,
    // Local edits and habits changed by sync (only those are rescheduled).
    changes: _merge(service.habitChanges, service.remoteHabitChanges),
    now: ref.watch(clockProvider),
  );
  ref.onDispose(controller.dispose);
  return controller;
});

Stream<T> _merge<T>(Stream<T> a, Stream<T> b) {
  late StreamController<T> controller;
  final subs = <StreamSubscription<T>>[];
  controller = StreamController<T>(
    onListen: () {
      for (final s in [a, b]) {
        subs.add(s.listen(controller.add, onError: controller.addError));
      }
    },
    onCancel: () async {
      for (final s in subs) {
        await s.cancel();
      }
    },
  );
  return controller.stream;
}
