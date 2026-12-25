import 'package:flutter/foundation.dart';

import '../notification_taps.dart';
import '../reminder_request.dart';
import '../scheduler/notification_scheduler.dart';
import 'notification_entry.dart';
import 'notification_inbox_store.dart';
import 'notification_rules.dart';

/// The missed-notifications handling and the notifications list
/// (docs/NOTIFICATIONS.md "Missed notifications"):
///
/// * [reconcile] on app open and resume (before the re-plans): every
///   scheduled notification whose time came while the app was away goes
///   into the list; the one-shots among them are cleared from the
///   notification shade (and from the OS, if it still held them back); at
///   most ONE, the most recent still relevant, is offered as an in-app
///   banner ([pendingBanner]), unless the app was opened from a
///   notification;
/// * [recordTap]: a tapped notification is listed (read);
/// * [markAllRead], [clear] for the list screen.
class NotificationInbox {
  final NotificationInboxStore store;

  /// The platform scheduler (not the recording one): clears the shade.
  final NotificationScheduler platform;
  final DateTime Function() now;

  /// The relevance rules with the live data ([isNotificationRelevant]).
  final bool Function(NotificationEntry entry) isRelevant;

  /// A tap this recent means the app was opened from a notification: no
  /// banner on top of it.
  final Duration tapGrace;

  NotificationInbox({
    required this.store,
    required this.platform,
    required this.now,
    required this.isRelevant,
    this.tapGrace = const Duration(seconds: 30),
  });

  /// The one missed notification to show as a banner, or `null`. The UI
  /// shows it and calls [takeBanner].
  final ValueNotifier<NotificationEntry?> pendingBanner = ValueNotifier(null);

  DateTime? _lastTapAt;
  Future<void> _queue = Future.value();

  ValueListenable<List<NotificationEntry>> get entries => store.entries;

  Future<T> _serial<T>(Future<T> Function() task) {
    final result = _queue.then((_) => task());
    _queue = result.then<void>(
      (_) {},
      onError: (Object e, StackTrace st) {
        debugPrint('Notification inbox: $e\n$st');
      },
    );
    return result;
  }

  /// Lists what fired while the app was away and picks the banner (when
  /// [offerBanner]; off when going to the background, so what fired while
  /// the app was open is listed but never offered again). Returns the
  /// banner entry.
  Future<NotificationEntry?> reconcile({bool offerBanner = true}) =>
      _serial(() async {
        // Reports the tap that launched the app first (see recordTap).
        await platform.initialize();
        final at = now();
        final fresh = await store.collectDue(at);
        // Going to the background: what fired while the app was open stays
        // in the shade (the user may still tap it); only listed.
        if (!offerBanner) return null;
        final oneShots = {
          for (final e in fresh)
            if (_wasOneShot(e)) e.notificationId,
        };
        // Already shown by the OS, or still held back by it (Android defers
        // inexact alarms, then posts them all at once when the app wakes):
        // the list has them now, so the shade does not pile up.
        if (oneShots.isNotEmpty) await platform.cancel(oneShots);
        final tap = _lastTapAt;
        if (tap != null && at.difference(tap) < tapGrace) {
          pendingBanner.value = null;
          return null;
        }
        final pick = pickMissedBanner(fresh, isRelevant);
        if (pick != null) pendingBanner.value = pick;
        return pick;
      });

  /// A one-shot left the ledger; a repeat is still scheduled.
  bool _wasOneShot(NotificationEntry e) {
    final s = store.scheduledById(e.notificationId);
    return s == null || s.repeat == ReminderRepeat.once;
  }

  /// Hands the banner to the UI (once).
  NotificationEntry? takeBanner() {
    final e = pendingBanner.value;
    pendingBanner.value = null;
    return e;
  }

  /// A notification was tapped (or its banner / list row): it is listed,
  /// read. Best effort: a tap without a known entry is listed from the
  /// ledger, else with a generic title.
  void recordTap(NotificationTap tap) {
    final at = now();
    _lastTapAt = at;
    // The banner would repeat what the user just opened.
    pendingBanner.value = null;
    final payload = tap.payload;
    if (payload == null || payload.isEmpty) return;
    _serial(() async {
      final id = tap.id;
      if (id != null) await store.collectDue(at, ids: [id]);
      final match = store.entries.value
          .where(
            (e) =>
                e.payload == payload && (id == null || e.notificationId == id),
          )
          .firstOrNull;
      if (match != null) {
        await store.markRead([match]);
        return;
      }
      await store.putEntry(
        NotificationEntry(
          notificationId: id ?? 0,
          payload: payload,
          title: _fallbackTitle(notificationKindOf(payload, id: id)),
          body: '',
          firedAt: at,
          read: true,
        ),
        now: at,
      );
    });
  }

  Future<void> markAllRead() => _serial(store.markAllRead);

  Future<void> markRead(NotificationEntry e) =>
      _serial(() => store.markRead([e]));

  Future<void> clear() => _serial(store.clearEntries);

  /// See [NotificationInboxStore.bindOwner] (`''`: signed out).
  Future<void> bindOwner(String userId) =>
      _serial(() => store.bindOwner(userId));

  /// Completes when the queued work is done (tests).
  Future<void> get idle => _queue;

  void dispose() => pendingBanner.dispose();
}

String _fallbackTitle(NotificationKind kind) => switch (kind) {
  NotificationKind.lead => 'A block starts soon',
  NotificationKind.start => 'A block is starting',
  NotificationKind.phase => 'Focus timer',
  NotificationKind.blockDone => 'Block done',
  NotificationKind.deadline => 'A goal date is near',
  NotificationKind.planTask => 'A task is due soon',
  NotificationKind.habit => 'Habit reminder',
  NotificationKind.test => 'Test reminder',
  NotificationKind.projectOther => 'Project reminder',
};
