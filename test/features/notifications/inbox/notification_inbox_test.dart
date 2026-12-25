import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/notifications/inbox/notification_entry.dart';
import 'package:habit_quest/features/notifications/inbox/notification_inbox.dart';
import 'package:habit_quest/features/notifications/inbox/notification_inbox_store.dart';
import 'package:habit_quest/features/notifications/inbox/recording_notification_scheduler.dart';
import 'package:habit_quest/features/notifications/notification_taps.dart';
import 'package:habit_quest/features/notifications/reminder_request.dart';
import 'package:habit_quest/features/notifications/scheduler/fake_notification_scheduler.dart';

import '../../focus/focus_test_helpers.dart' show FakeClock;

void main() {
  late FakeClock clock;
  late FakeNotificationScheduler platform;
  late NotificationInboxStore store;
  late RecordingNotificationScheduler scheduler;

  setUp(() {
    clock = FakeClock(DateTime(2026, 1, 5, 8));
    platform = FakeNotificationScheduler();
    store = NotificationInboxStore(MemoryStringStore());
    scheduler = RecordingNotificationScheduler(
      inner: platform,
      store: store,
      now: clock.call,
    );
  });

  ReminderRequest req(
    int id,
    DateTime at, {
    ReminderRepeat repeat = ReminderRepeat.once,
    String? payload,
  }) => ReminderRequest(
    id: id,
    habitId: payload ?? 'h$id',
    slot: 0,
    title: 'Title $id',
    body: 'Body $id',
    repeat: repeat,
    firstFire: at,
  );

  NotificationInbox inbox({Set<int> relevant = const {}}) => NotificationInbox(
    store: store,
    platform: scheduler,
    now: clock.call,
    isRelevant: (e) => relevant.contains(e.notificationId),
  );

  group('the recording scheduler', () {
    test('never hands the platform a past time', () async {
      await scheduler.schedule([
        req(1, DateTime(2026, 1, 5, 7)), // past one-shot: dropped
        req(2, DateTime(2026, 1, 5, 9)),
        req(3, DateTime(2026, 1, 4, 7, 30), repeat: ReminderRepeat.daily),
      ]);
      expect(platform.pending.keys, unorderedEquals([2, 3]));
      expect(platform.pending[3]!.firstFire, DateTime(2026, 1, 6, 7, 30));
      expect(
        platform.pending.values.every((r) => r.firstFire.isAfter(clock())),
        isTrue,
      );
      expect(store.scheduled.map((s) => s.id), unorderedEquals([2, 3]));
    });

    test(
      'a cancelled notification whose time came is listed, not lost',
      () async {
        await scheduler.schedule([req(1, DateTime(2026, 1, 5, 9))]);
        clock.now = DateTime(2026, 1, 5, 9, 30);
        await scheduler.cancel([1]);
        expect(store.scheduled, isEmpty);
        expect(store.entries.value.single.notificationId, 1);
        expect(store.entries.value.single.firedAt, DateTime(2026, 1, 5, 9));
      },
    );
  });

  group('reconcile on app open', () {
    test('lists what fired while away, clears the one-shots from the shade, '
        'and offers only the latest relevant one', () async {
      await scheduler.schedule([
        req(1, DateTime(2026, 1, 5, 9)),
        req(2, DateTime(2026, 1, 5, 10)),
        req(3, DateTime(2026, 1, 5, 11)),
        req(4, DateTime(2026, 1, 5, 8, 30), repeat: ReminderRepeat.daily),
        req(5, DateTime(2026, 1, 5, 18)), // still ahead
      ]);
      platform.calls.clear();
      clock.now = DateTime(2026, 1, 5, 12);
      // #3 (11:00) is stale; #1 and #2 are still relevant.
      final box = inbox(relevant: {1, 2, 4});
      final banner = await box.reconcile();

      expect(banner?.notificationId, 2);
      expect(box.pendingBanner.value?.notificationId, 2);
      expect(
        store.entries.value.map((e) => e.notificationId),
        [3, 2, 1, 4], // newest first
      );
      // The one-shots that fired are cleared from the shade / the OS; the
      // daily repeat and the future one stay scheduled.
      expect(platform.pending.keys, unorderedEquals([4, 5]));
      expect(store.scheduledById(4)!.fireAt, DateTime(2026, 1, 6, 8, 30));

      // Nothing new on the next resume: no second banner.
      box.takeBanner();
      expect(await box.reconcile(), isNull);
      expect(box.pendingBanner.value, isNull);
    });

    test('no banner when nothing still relevant', () async {
      await scheduler.schedule([req(1, DateTime(2026, 1, 5, 9))]);
      clock.now = DateTime(2026, 1, 5, 12);
      final box = inbox();
      expect(await box.reconcile(), isNull);
      expect(store.entries.value, hasLength(1));
    });

    test('opened from a notification: listed as read, no banner', () async {
      await scheduler.schedule([
        req(1, DateTime(2026, 1, 5, 9)),
        req(2, DateTime(2026, 1, 5, 10)),
      ]);
      clock.now = DateTime(2026, 1, 5, 10, 5);
      final box = inbox(relevant: {1, 2});
      box.recordTap(const NotificationTap(payload: 'h2', id: 2, launch: true));
      expect(await box.reconcile(), isNull);
      final tapped = store.entries.value.firstWhere(
        (e) => e.notificationId == 2,
      );
      expect(tapped.read, isTrue);
    });

    test('going to the background lists without offering', () async {
      await scheduler.schedule([req(1, DateTime(2026, 1, 5, 9))]);
      clock.now = DateTime(2026, 1, 5, 9, 1);
      final box = inbox(relevant: {1});
      expect(await box.reconcile(offerBanner: false), isNull);
      expect(store.entries.value, hasLength(1));
      // Seen while the app was open: not offered on the next resume.
      expect(await box.reconcile(), isNull);
    });
  });

  test('a tap with no scheduled entry is still listed (best effort)', () async {
    final box = inbox();
    box.recordTap(const NotificationTap(payload: 'h9', id: 9));
    await box.idle;
    final e = store.entries.value.single;
    expect(e.read, isTrue);
    expect(e.kind, NotificationKind.habit);
  });

  test('per account: another account or a sign-out drops the list', () async {
    await store.bindOwner('u1');
    await store.putEntry(
      NotificationEntry(
        notificationId: 1,
        payload: 'h1',
        title: 't',
        body: '',
        firedAt: clock(),
      ),
      now: clock(),
    );
    await store.bindOwner('u1');
    expect(store.entries.value, hasLength(1));
    await store.bindOwner('');
    expect(store.entries.value, isEmpty);
    expect(store.owner, '');
  });

  test('mark all read and clear', () async {
    for (var i = 1; i <= 3; i++) {
      await store.putEntry(
        NotificationEntry(
          notificationId: i,
          payload: 'h$i',
          title: 't',
          body: '',
          firedAt: clock().subtract(Duration(hours: i)),
        ),
        now: clock(),
      );
    }
    final box = inbox();
    expect(store.unreadCount, 3);
    await box.markAllRead();
    expect(store.unreadCount, 0);
    await box.clear();
    expect(store.entries.value, isEmpty);
  });
}
