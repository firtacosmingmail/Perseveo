import 'package:flutter/foundation.dart';

import '../../../data/sync/string_store.dart';
import '../reminder_request.dart';
import 'notification_entry.dart';
import 'notification_rules.dart';

/// Device-local storage of the notifications list (never synced), one
/// account at a time:
///
/// * `e|<entry key>`: a [NotificationEntry] (what fired);
/// * `s|<notification id>`: a [ScheduledNotification] (what the app asked
///   the OS to show and has not fired yet, "the ledger");
/// * `owner`: the account the entries belong to (`''` signed out).
///
/// [entries] (newest first) is what the list and the Today bell show.
class NotificationInboxStore {
  static const boxName = 'notification_inbox';
  static const _entryPrefix = 'e|';
  static const _scheduledPrefix = 's|';
  static const _owner = 'owner';

  final StringStore _store;

  /// The entries, newest first (pruned to 14 days / 100 items).
  final ValueNotifier<List<NotificationEntry>> entries;

  NotificationInboxStore(this._store) : entries = ValueNotifier(const []) {
    entries.value = _readEntries();
  }

  List<NotificationEntry> _readEntries() {
    final out = <NotificationEntry>[];
    for (final k in _store.keys) {
      if (!k.startsWith(_entryPrefix)) continue;
      final e = NotificationEntry.decode(_store.get(k) ?? '');
      if (e != null) out.add(e);
    }
    out.sort((a, b) {
      final c = b.firedAt.compareTo(a.firedAt);
      return c != 0 ? c : b.notificationId.compareTo(a.notificationId);
    });
    return out;
  }

  int get unreadCount => entries.value.where((e) => !e.read).length;

  // Ledger -------------------------------------------------------------------

  List<ScheduledNotification> get scheduled => [
    for (final k in _store.keys)
      if (k.startsWith(_scheduledPrefix))
        ?ScheduledNotification.decode(_store.get(k) ?? ''),
  ];

  ScheduledNotification? scheduledById(int id) =>
      ScheduledNotification.decode(_store.get('$_scheduledPrefix$id') ?? '');

  Future<void> putScheduled(Iterable<ReminderRequest> requests) async {
    for (final r in requests) {
      await _store.put(
        '$_scheduledPrefix${r.id}',
        ScheduledNotification.of(r).encode(),
      );
    }
  }

  Future<void> removeScheduled(Iterable<int> ids) async {
    for (final id in ids) {
      await _store.delete('$_scheduledPrefix$id');
    }
  }

  /// Moves every ledger entry due at [now] (only those in [ids] when
  /// given) into the list: a one-shot leaves the ledger, a repeat stays
  /// with its next occurrence (only its latest past occurrence is listed).
  /// Returns the entries added (not those already listed), newest first.
  Future<List<NotificationEntry>> collectDue(
    DateTime now, {
    Iterable<int>? ids,
  }) async {
    final only = ids?.toSet();
    final added = <NotificationEntry>[];
    for (final s in scheduled) {
      if (only != null && !only.contains(s.id)) continue;
      final last = lastOccurrenceAtOrBefore(s.fireAt, s.repeat, now);
      if (last == null) continue;
      if (s.repeat == ReminderRepeat.once) {
        await _store.delete('$_scheduledPrefix${s.id}');
      } else {
        await _store.put(
          '$_scheduledPrefix${s.id}',
          s.at(nextOccurrenceAfter(s.fireAt, s.repeat, now)).encode(),
        );
      }
      final entry = NotificationEntry(
        notificationId: s.id,
        payload: s.payload,
        title: s.title,
        body: s.body,
        firedAt: last,
      );
      if (_store.get('$_entryPrefix${entry.key}') != null) continue;
      await _store.put('$_entryPrefix${entry.key}', entry.encode());
      added.add(entry);
    }
    if (added.isNotEmpty) await _prune(now);
    added.sort((a, b) => b.firedAt.compareTo(a.firedAt));
    return added;
  }

  // Entries ------------------------------------------------------------------

  /// Adds or replaces [entry].
  Future<void> putEntry(
    NotificationEntry entry, {
    required DateTime now,
  }) async {
    await _store.put('$_entryPrefix${entry.key}', entry.encode());
    await _prune(now);
  }

  Future<void> markRead(Iterable<NotificationEntry> list) async {
    var changed = false;
    for (final e in list) {
      if (e.read) continue;
      final k = '$_entryPrefix${e.key}';
      if (_store.get(k) == null) continue;
      await _store.put(k, e.copyWith(read: true).encode());
      changed = true;
    }
    if (changed) entries.value = _readEntries();
  }

  Future<void> markAllRead() => markRead(entries.value);

  /// Empties the list (the ledger stays: those have not fired yet).
  Future<void> clearEntries() async {
    for (final k in _store.keys) {
      if (k.startsWith(_entryPrefix)) await _store.delete(k);
    }
    entries.value = const [];
  }

  Future<void> _prune(DateTime now) async {
    final all = _readEntries();
    final keep = {for (final e in prunedEntries(all, now: now)) e.key};
    for (final e in all) {
      if (!keep.contains(e.key)) await _store.delete('$_entryPrefix${e.key}');
    }
    entries.value = all.where((e) => keep.contains(e.key)).toList();
  }

  // Account ------------------------------------------------------------------

  String? get owner => _store.get(_owner);

  /// Ties the list to [userId] (`''`: signed out). Another account's (or
  /// a signed-out) list is dropped, ledger included: the list is per
  /// account and never synced.
  Future<void> bindOwner(String userId) async {
    final next = userId;
    final current = owner;
    if (current == next) return;
    if (current != null) await clearAll();
    await _store.put(_owner, next);
  }

  /// Everything (account deletion, account switch).
  Future<void> clearAll() async {
    await _store.clear();
    entries.value = const [];
  }

  void dispose() => entries.dispose();
}
