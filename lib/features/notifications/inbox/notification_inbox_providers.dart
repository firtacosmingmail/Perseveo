import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/feature_flags.dart';
import '../../../data/sync/string_store.dart';
import '../../../domain/providers.dart';
import '../../focus/focus_providers.dart';
import '../../projects/projects_providers.dart';
import '../notification_taps.dart';
import '../notifications_providers.dart';
import 'notification_entry.dart';
import 'notification_inbox.dart';
import 'notification_inbox_store.dart';
import 'notification_rules.dart';

/// Storage of the notifications list. `main.dart` overrides it with a
/// hive-backed store; tests get an in-memory one.
final notificationInboxStoreProvider = Provider<NotificationInboxStore>((ref) {
  final store = NotificationInboxStore(MemoryStringStore());
  ref.onDispose(store.dispose);
  return store;
});

/// The relevance rules against the live data (read when they run).
final Provider<bool Function(NotificationEntry)> notificationRelevanceProvider =
    Provider<bool Function(NotificationEntry)>((ref) {
      return (entry) {
        final habits = ref.read(habitServiceProvider).repository;
        final focus = ref.read(featureFlagsProvider).focusTimer
            ? ref.read(focusServiceProvider).active
            : null;
        final context = RelevanceContext(
          now: ref.read(clockProvider)(),
          data: ref.read(projectRepositoryProvider).getData(),
          activeFocus: focus,
          habit: habits.getHabit,
          checkedIn: (id, day) => habits.getCompletions().isCompleted(id, day),
        );
        return isNotificationRelevant(entry, context);
      };
    });

/// Carries the taps from the tap hub to the inbox without a provider cycle
/// (inbox → scheduler → tap hub → inbox). Taps seen before the inbox
/// exists are kept (a few) and handed over when it starts listening.
class NotificationTapRelay {
  final List<NotificationTap> _early = [];
  void Function(NotificationTap)? _listener;

  void add(NotificationTap tap) {
    final l = _listener;
    if (l != null) {
      l(tap);
    } else {
      if (_early.length >= 4) _early.removeAt(0);
      _early.add(tap);
    }
  }

  void listen(void Function(NotificationTap) listener) {
    _listener = listener;
    final kept = List.of(_early);
    _early.clear();
    kept.forEach(listener);
  }

  void cancel() => _listener = null;
}

final notificationTapRelayProvider = Provider<NotificationTapRelay>(
  (ref) => NotificationTapRelay(),
);

/// The missed-notifications handling and the list (see [NotificationInbox]).
final Provider<NotificationInbox> notificationInboxProvider = Provider((ref) {
  final inbox = NotificationInbox(
    store: ref.watch(notificationInboxStoreProvider),
    platform: ref.watch(notificationSchedulerProvider),
    now: ref.watch(clockProvider),
    isRelevant: (e) => ref.read(notificationRelevanceProvider)(e),
  );
  final relay = ref.watch(notificationTapRelayProvider)
    ..listen(inbox.recordTap);
  ref.onDispose(() {
    relay.cancel();
    inbox.dispose();
  });
  return inbox;
});

/// The list, newest first (rebuilds on every change).
final notificationEntriesProvider = Provider<List<NotificationEntry>>((ref) {
  final entries = ref.watch(notificationInboxStoreProvider).entries;
  void changed() => ref.invalidateSelf();
  entries.addListener(changed);
  ref.onDispose(() => entries.removeListener(changed));
  return entries.value;
});

/// How many entries are unread (the Today bell's dot).
final unreadNotificationsProvider = Provider<int>(
  (ref) => ref.watch(notificationEntriesProvider).where((e) => !e.read).length,
);
