/// "Day pass": a free account unlocks one Plus feature for a while (24 h by
/// default), for example after watching an opt-in rewarded ad
/// (`lib/features/ads/rewarded_day_pass.dart`). Stored on this device only
/// (never synced): losing it costs the user at most one day.
///
/// A future Plus feature checks it next to the plan:
///
/// ```dart
/// final canUse = entitlements.plan != Plan.free ||
///     ref.read(dayPassStoreProvider).isUnlocked(DayPassFeature.forecast);
/// ```
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sync/string_store.dart';
import '../../domain/providers.dart';

/// The feature keys a day pass can unlock. None is offered yet: the first
/// Plus-only features (#66 forecast, #68 printable week) will use these.
abstract final class DayPassFeature {
  static const forecast = 'forecast';
  static const printableWeek = 'printable_week';
}

/// Per feature key, until when it is unlocked (`unlockedFeaturesUntil`),
/// in a [StringStore] (a hive box in the app, memory in tests).
class DayPassStore {
  static const boxName = 'day_passes';

  /// How long one pass lasts.
  static const defaultLength = Duration(hours: 24);

  final StringStore _store;
  final DateTime Function() _clock;

  DayPassStore(this._store, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  /// Until when [featureKey] is unlocked, or `null` when it never was or
  /// the stored value is unreadable. May be in the past (expired).
  DateTime? unlockedUntil(String featureKey) {
    final raw = _store.get(featureKey);
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  /// Whether [featureKey] is unlocked right now.
  bool isUnlocked(String featureKey) {
    final until = unlockedUntil(featureKey);
    return until != null && _clock().isBefore(until);
  }

  /// Every feature unlocked right now, with its end.
  Map<String, DateTime> get unlockedFeaturesUntil => {
    for (final k in _store.keys)
      if (isUnlocked(k)) k: unlockedUntil(k)!,
  };

  /// Unlocks [featureKey] for [length] from now. A pass that already runs
  /// longer is kept (never shortened). Returns the new end.
  Future<DateTime> grant(
    String featureKey, {
    Duration length = defaultLength,
  }) async {
    final next = _clock().add(length);
    final current = unlockedUntil(featureKey);
    final until = current != null && current.isAfter(next) ? current : next;
    await _store.put(featureKey, until.toUtc().toIso8601String());
    return until;
  }

  /// Forgets expired passes.
  Future<void> pruneExpired() async {
    for (final k in _store.keys.toList()) {
      if (!isUnlocked(k)) await _store.delete(k);
    }
  }
}

/// The day passes of this device. `main.dart` overrides it with a hive-backed
/// store; the default keeps them in memory (tests).
final dayPassStoreProvider = Provider<DayPassStore>(
  (ref) => DayPassStore(
    MemoryStringStore(),
    clock: () => ref.read(clockProvider)(),
  ),
);
