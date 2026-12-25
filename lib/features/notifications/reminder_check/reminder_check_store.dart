import 'dart:convert';
import 'dart:developer' as developer;

import '../../../data/sync/string_store.dart';
import 'reminder_recheck.dart';

/// Device-local state of the reminder check in the hive box [boxName]
/// (JSON strings, never synced: whether reminders arrive is a property of
/// this phone):
///
/// | key | value |
/// |---|---|
/// | `recheck` | `RecheckState.toJson()` |
/// | `lastDeliveredAt` | ISO time a reminder was last seen delivered |
class ReminderCheckStore {
  static const boxName = 'reminder_check';

  final StringStore _store;

  ReminderCheckStore(this._store);

  RecheckState get recheck {
    final raw = _store.get('recheck');
    if (raw == null) return RecheckState.initial;
    try {
      return RecheckState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object catch (e) {
      developer.log('Unreadable reminder re-check: $e', name: 'Reminders');
      return RecheckState.initial;
    }
  }

  Future<void> saveRecheck(RecheckState state) =>
      _store.put('recheck', jsonEncode(state.toJson()));

  DateTime? get lastDeliveredAt {
    final raw = _store.get('lastDeliveredAt');
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  /// Records that a reminder was seen delivered at [at] (keeps the latest).
  Future<void> recordDelivered(DateTime at) async {
    final last = lastDeliveredAt;
    if (last != null && !at.isAfter(last)) return;
    await _store.put('lastDeliveredAt', at.toUtc().toIso8601String());
  }
}
