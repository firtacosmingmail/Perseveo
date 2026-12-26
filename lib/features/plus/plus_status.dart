import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sync/string_store.dart';
import '../../domain/providers.dart';
import '../auth/auth_providers.dart';
import 'plus_models.dart';
import 'purchases_service.dart';

/// The last known Plus state per account, on this device (never synced), so
/// an offline start doesn't flip a paying user to the free plan before
/// RevenueCat answers. Keyed by the Supabase user id.
class PlusStatusCache {
  static const boxName = 'plus_status';

  /// How long after the cached end of a Plus period it still counts while
  /// RevenueCat can't be reached (a renewal the device hasn't seen yet).
  static const grace = Duration(days: 3);

  final StringStore _store;

  PlusStatusCache(this._store);

  /// The cached state of [userId], or `null` when there is none. A cached
  /// Plus period that ended more than [grace] before [now] reads as free.
  PlusCustomer? read(String userId, DateTime now) {
    final raw = _store.get(userId);
    if (raw == null) return null;
    PlusCustomer? c;
    try {
      c = PlusCustomer.fromJson(jsonDecode(raw));
    } on FormatException {
      c = null;
    }
    if (c == null) return null;
    final end = c.expiresAt;
    if (c.plusActive && end != null && now.isAfter(end.add(grace))) {
      return PlusCustomer(plusActive: false, managementUrl: c.managementUrl);
    }
    return c;
  }

  Future<void> write(String userId, PlusCustomer customer) =>
      _store.put(userId, jsonEncode(customer.toJson()));

  Future<void> clear() => _store.clear();
}

/// The device's Plus cache. `main.dart` overrides it with a hive-backed
/// store; the default keeps it in memory (tests).
final plusStatusCacheProvider = Provider<PlusStatusCache>(
  (ref) => PlusStatusCache(MemoryStringStore()),
);

/// Where the current [PlusState] comes from.
enum PlusSource {
  /// Nothing known yet (or purchases are not available in this build).
  none,

  /// The cached last-known state; RevenueCat hasn't answered yet.
  cache,

  /// RevenueCat answered (or its listener pushed an update).
  live,
}

/// The signed-in account's Plus state.
class PlusState {
  final PlusCustomer customer;
  final PlusSource source;

  const PlusState(this.customer, this.source);

  static const unknown = PlusState(PlusCustomer.free, PlusSource.none);

  bool get isPlus => customer.plusActive;

  @override
  bool operator ==(Object other) =>
      other is PlusState && other.customer == customer && other.source == source;

  @override
  int get hashCode => Object.hash(customer, source);

  @override
  String toString() => 'PlusState($customer, ${source.name})';
}

/// The signed-in user id: `null` while the session is being read, `''`
/// when signed out. Changes only when the user changes (not on token
/// refreshes).
final _plusUserIdProvider = Provider<String?>(
  (ref) => ref.watch(
    authControllerProvider.select(
      (s) => switch (s) {
        SignedIn(:final session) => session.user.id,
        SignedOut() => '',
        AuthUnknown() => null,
      },
    ),
  ),
);

/// Follows RevenueCat for the signed-in account (docs/PLUS.md):
///
/// * sign-in (or a restored session): starts the SDK as the Supabase user
///   id (`logIn`), shows the cached state at once, then RevenueCat's;
/// * sign-out and account deletion (both end in `SignedOut`): `logOut`, so
///   the next account on the device starts clean;
/// * the SDK's customer-info listener keeps it live (renewal, expiry, a
///   purchase on another device, the end of a trial), and every answer is
///   cached for the next offline start.
///
/// Without purchases in this build ([PurchasesService.isAvailable] false)
/// it stays [PlusState.unknown] (the free plan) and never reads the auth
/// state.
class PlusController extends Notifier<PlusState> {
  String? _userId;

  PurchasesService get _service => ref.read(purchasesServiceProvider);
  PlusStatusCache get _cache => ref.read(plusStatusCacheProvider);

  @override
  PlusState build() {
    final service = ref.watch(purchasesServiceProvider);
    if (!service.isAvailable) return PlusState.unknown;
    final userId = ref.watch(_plusUserIdProvider);
    _userId = userId;
    service.addListener(_onUpdate);
    ref.onDispose(() => service.removeListener(_onUpdate));
    if (userId == null) return PlusState.unknown;
    if (userId.isEmpty) {
      unawaited(Future.microtask(service.logOut));
      return PlusState.unknown;
    }
    unawaited(Future.microtask(() => _refresh(userId)));
    final cached = _cache.read(userId, ref.read(clockProvider)());
    return cached == null
        ? PlusState.unknown
        : PlusState(cached, PlusSource.cache);
  }

  Future<void> _refresh(String userId) async {
    try {
      await _service.configure(userId: userId);
      final customer = await _service.logIn(userId);
      await _apply(userId, customer);
    } on PurchasesException catch (e) {
      // Offline: keep the cached state.
      developer.log('Plus status not refreshed: ${e.code}', name: 'Plus');
    } on Object catch (e) {
      developer.log('Plus status not refreshed: $e', name: 'Plus');
    }
  }

  void _onUpdate(PlusCustomer customer) {
    final userId = _userId;
    if (userId == null || userId.isEmpty) return;
    unawaited(_apply(userId, customer));
  }

  Future<void> _apply(String userId, PlusCustomer customer) async {
    if (!ref.mounted || userId != _userId) return;
    state = PlusState(customer, PlusSource.live);
    await _cache.write(userId, customer);
  }

  /// Applies a purchase or restore answer right away (the listener brings
  /// the same state a moment later).
  Future<void> applyCustomer(PlusCustomer customer) async {
    final userId = _userId;
    if (userId == null || userId.isEmpty) return;
    await _apply(userId, customer);
  }

  /// Asks RevenueCat again (e.g. the paywall opened).
  Future<void> refresh() async {
    final userId = _userId;
    if (userId == null || userId.isEmpty) return;
    await _refresh(userId);
  }
}

/// The signed-in account's Plus state; see [PlusController].
final plusControllerProvider = NotifierProvider<PlusController, PlusState>(
  PlusController.new,
);
