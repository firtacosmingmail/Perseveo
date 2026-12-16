/// The reminder check (docs/NOTIFICATIONS.md "Reminder check"): the test
/// reminder of the setup wizard and Settings, and the one-time week-2
/// re-check with its Today warning.
///
/// `main.dart` overrides [reminderCheckStoreProvider] with a hive-backed
/// store; tests get an in-memory one and override [reminderHealthProvider]
/// with a `FakeReminderHealth`.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_providers.dart';
import '../../../core/config/feature_flags.dart';
import '../../../data/sync/string_store.dart';
import '../../../domain/providers.dart';
import '../../projects/notifications/project_notification_planner.dart';
import '../../projects/notifications/project_notifications_providers.dart';
import '../../projects/projects_providers.dart';
import '../reminder_request.dart';
import '../scheduler/notification_scheduler.dart';
import 'reminder_check_store.dart';
import 'reminder_health.dart';
import 'reminder_recheck.dart';

/// The test reminder's notification id: outside the habit and Projects
/// ranges (their controllers never cancel it) and clear of the focus ids.
const kReminderTestNotificationId = -0x524D54; // "RMT"

/// The test reminder's payload (a tap on it opens the app where it was).
const kReminderTestPayload = 'reminder_test';

/// How long after "Send" the test reminder fires: long enough to leave the
/// app or lock the phone, short enough to wait for.
const kReminderTestDelay = Duration(seconds: 5);

final reminderCheckStoreProvider = Provider<ReminderCheckStore>(
  (ref) => ReminderCheckStore(MemoryStringStore()),
);

/// The platform probe (Android / iOS), a no-op elsewhere.
final reminderHealthProvider = Provider<ReminderHealthProbe>(
  (ref) => ReminderPlatform.current == ReminderPlatform.other
      ? const NoopReminderHealth()
      : PlatformReminderHealth(),
);

/// Which fix guidance to show (override in tests).
final reminderPlatformProvider = Provider<ReminderPlatform>(
  (ref) => ReminderPlatform.current,
);

/// The `platform` analytics property (override in tests).
final reminderAnalyticsPlatformProvider = Provider<String>(
  (ref) => ReminderPlatform.analyticsName,
);

/// Whether this platform can test reminders: the mobile apps (the
/// Projects scheduler is a no-op on the web and desktop).
final reminderCheckSupportedProvider = Provider<bool>(
  (ref) =>
      ref.watch(projectNotificationSchedulerProvider)
          is! NoopNotificationScheduler,
);

/// The re-check state, with the actions of the test and the re-check.
final reminderCheckProvider =
    NotifierProvider<ReminderCheckNotifier, RecheckState>(
      ReminderCheckNotifier.new,
    );

class ReminderCheckNotifier extends Notifier<RecheckState> {
  bool _running = false;

  @override
  RecheckState build() => ref.watch(reminderCheckStoreProvider).recheck;

  ReminderCheckStore get _store => ref.read(reminderCheckStoreProvider);
  NotificationScheduler get _scheduler =>
      ref.read(projectNotificationSchedulerProvider);
  DateTime _now() => ref.read(clockProvider)();

  Future<void> _save(RecheckState next) async {
    if (next == state) return;
    state = next;
    await _store.saveRecheck(next);
  }

  /// Schedules the test reminder [kReminderTestDelay] from now (through
  /// the same scheduler, channel and alarm mode as the real reminders).
  Future<void> sendTest() async {
    final scheduler = _scheduler;
    await scheduler.cancel(const [kReminderTestNotificationId]);
    await scheduler.schedule([
      ReminderRequest(
        id: kReminderTestNotificationId,
        habitId: kReminderTestPayload,
        slot: 0,
        title: '🔔 Test reminder',
        body:
            'This is how your reminders look. Back in Perseveo, tap '
            '"I got it".',
        repeat: ReminderRepeat.once,
        firstFire: _now().add(kReminderTestDelay),
      ),
    ]);
  }

  /// The user's answer to the test from [source].
  Future<void> recordTest(
    ReminderTestResult result,
    ReminderTestSource source,
  ) async {
    ref
        .read(analyticsProvider)
        .reminderTest(
          result,
          source: source,
          platform: ref.read(reminderAnalyticsPlatformProvider),
        );
    if (result == ReminderTestResult.passed) {
      // The test itself proves delivery; it is never counted for the
      // re-check (evidence must come after setup).
      await _store.recordDelivered(_now());
    }
    // An existing user's first test from Settings counts as the setup.
    if (source == ReminderTestSource.settings &&
        result != ReminderTestResult.skipped) {
      await markSetup();
    }
  }

  /// Reminders were set up now (the wizard finished): the re-check runs
  /// from day 10. Kept if already set.
  Future<void> markSetup() => _save(state.withSetup(_now()));

  /// Notes reminders seen on screen, then runs the re-check when it is due.
  ///
  /// [checkPending]: compare the planned reminders with the ones the system
  /// has waiting. Only on app start, before the Projects controller
  /// re-plans (on resume a re-plan may be running).
  Future<void> runIfDue({bool checkPending = true}) async {
    if (_running || !ref.read(reminderCheckSupportedProvider)) return;
    _running = true;
    try {
      await _runIfDue(checkPending);
    } catch (e, st) {
      debugPrint('Reminder check: $e\n$st');
    } finally {
      _running = false;
    }
  }

  Future<void> _runIfDue(bool checkPending) async {
    final probe = ref.read(reminderHealthProvider);
    final now = _now();
    if (((await probe.shownReminderCount()) ?? 0) > 0) {
      await _store.recordDelivered(now);
    }
    final before = state;
    if (!before.isDue(now)) return;
    final scheduler = _scheduler;
    final snapshot = ReminderHealthSnapshot(
      notificationsEnabled: await probe.notificationsEnabled(),
      exactAlarmsAllowed: scheduler is ExactAlarmAccess
          ? await (scheduler as ExactAlarmAccess).canScheduleExactAlarms()
          : null,
      ignoringBatteryOptimizations: await probe.ignoringBatteryOptimizations(),
      plannedIds: checkPending ? _plannedIds(now) : null,
      pendingIds: checkPending ? await scheduler.pendingIds() : const {},
      lastDeliveredAt: _store.lastDeliveredAt,
    );
    final issues = findReminderIssues(snapshot, setupAt: before.setupAt);
    final next = state.afterCheck(issues, now);
    await _save(next);
    if (next.showWarning && next.shows > before.shows) {
      ref
          .read(analyticsProvider)
          .reminderRecheckWarningShown(
            platform: ref.read(reminderAnalyticsPlatformProvider),
            issue: next.issues.first.name,
            shows: next.shows,
          );
    }
  }

  Set<int> _plannedIds(DateTime now) => {
    for (final n in planProjectNotifications(
      ref.read(projectRepositoryProvider).getData(),
      now: now,
      settings: ref.read(projectNotificationSettingsStoreProvider).value,
      focusTimer: ref.read(featureFlagsProvider).focusTimer,
    ))
      n.id,
  };

  /// The user closed the Today warning.
  Future<void> dismiss() => _save(state.dismiss(_now()));
}
