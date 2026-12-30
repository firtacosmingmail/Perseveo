import 'dart:convert';

import '../../core/config/feature_flags.dart';
import '../../data/sync/string_store.dart';

/// The last server answer of the remote feature flags, on this device, for
/// ONE account ([owner]; hive box [boxName], memory in tests). Never
/// synced.
///
/// A tester's `true` must never leak to the next account, so [read] only
/// answers for the owner, and [save] clears the box first when another
/// account (or the signed-out state) takes it over, like `QuotesCache`.
class FeatureFlagsCache {
  static const boxName = 'feature_flags_cache';

  /// Owner while signed out. Not a valid user id, so a sign-in clears it
  /// like any user change.
  static const anonymousOwner = '~signed-out';

  static const _ownerKey = 'owner';
  static const _flagsKey = 'flags';

  final StringStore _store;

  FeatureFlagsCache(this._store);

  String? get owner => _store.get(_ownerKey);

  bool belongsTo(String owner) => this.owner == owner;

  /// Clears everything when [owner] is not the cache's owner, then makes
  /// [owner] the owner.
  Future<void> claim(String owner) async {
    if (this.owner == owner) return;
    await _store.clear();
    await _store.put(_ownerKey, owner);
  }

  /// The cached flags of [owner], or `null` (another owner, nothing saved,
  /// or unreadable).
  RemoteFlags? read(String owner) {
    if (!belongsTo(owner)) return null;
    final raw = _store.get(_flagsKey);
    if (raw == null) return null;
    try {
      return RemoteFlags.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  /// Saves [flags] as [owner]'s (claiming the cache first).
  Future<void> save(String owner, RemoteFlags flags) async {
    await claim(owner);
    await _store.put(_flagsKey, jsonEncode(flags.toJson()));
  }

  Future<void> clear() => _store.clear();
}
