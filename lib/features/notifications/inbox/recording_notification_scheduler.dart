import '../reminder_request.dart';
import '../scheduler/notification_scheduler.dart';
import 'notification_inbox_store.dart';
import 'notification_rules.dart';

/// Wraps the platform scheduler (habit reminders, Projects notifications,
/// the focus timer and the test reminder all go through it):
///
/// * never hands the OS a fire time that has passed ([futureRequests]):
///   Android and iOS post such a notification at once;
/// * records what it scheduled in the ledger of [store], so the next app
///   open knows what fired while the app was closed;
/// * a cancelled or replaced notification whose time had already come is
///   moved into the notifications list first (it fired while the app was
///   open, or the OS dropped it), so a re-plan never loses it.
class RecordingNotificationScheduler
    implements NotificationScheduler, ExactAlarmAccess {
  final NotificationScheduler inner;
  final NotificationInboxStore store;
  final DateTime Function() now;

  RecordingNotificationScheduler({
    required this.inner,
    required this.store,
    required this.now,
  });

  @override
  Future<void> initialize() => inner.initialize();

  @override
  Future<bool> requestPermission() => inner.requestPermission();

  @override
  Future<void> schedule(List<ReminderRequest> requests) async {
    final at = now();
    final future = futureRequests(requests, now: at);
    try {
      await store.collectDue(at, ids: [for (final r in future) r.id]);
      await store.putScheduled(future);
    } on Object {
      // The list is best effort; scheduling must go on.
    }
    if (future.isEmpty) return;
    await inner.schedule(future);
  }

  @override
  Future<void> cancel(Iterable<int> ids) async {
    final list = ids.toList();
    try {
      await store.collectDue(now(), ids: list);
      await store.removeScheduled(list);
    } on Object {
      // Best effort.
    }
    await inner.cancel(list);
  }

  @override
  Future<Set<int>> pendingIds() => inner.pendingIds();

  @override
  void dispose() => inner.dispose();

  @override
  Future<bool?> canScheduleExactAlarms() async {
    final s = inner;
    return s is ExactAlarmAccess
        ? (s as ExactAlarmAccess).canScheduleExactAlarms()
        : null;
  }

  @override
  Future<void> requestExactAlarms() async {
    final s = inner;
    if (s is ExactAlarmAccess) {
      await (s as ExactAlarmAccess).requestExactAlarms();
    }
  }
}
