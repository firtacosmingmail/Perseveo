/// Remote feature flags (#84, README "Feature flags"): keeps the values of
/// `paywall` and `rewardedAds` for the current account, from the device
/// cache at once and from the `feature-flags` Edge Function in the
/// background.
///
/// `main.dart` overrides `remoteFeatureFlagsProvider` (in
/// `lib/core/config/feature_flags.dart`) with [featureFlagsControllerProvider],
/// so `featureFlagsProvider` merges these values live; tests that don't do
/// that get the build flags only and never touch the network.
library;

import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/remote/feature_flags_api.dart';
import '../../data/remote/http_feature_flags_api.dart';
import '../../data/sync/string_store.dart';
import '../../domain/providers.dart';
import '../auth/auth_providers.dart';
import 'feature_flags_cache.dart';

export 'feature_flags_cache.dart';

/// The `feature-flags` API (a fake in tests).
final featureFlagsApiProvider = Provider<FeatureFlagsApi>(
  (ref) => HttpFeatureFlagsApi(ref.watch(authenticatedTransportProvider)),
);

/// The device cache. In memory unless overridden (`main.dart` opens the
/// hive box [FeatureFlagsCache.boxName]).
final featureFlagsCacheProvider = Provider<FeatureFlagsCache>(
  (ref) => FeatureFlagsCache(MemoryStringStore()),
);

/// The platform sent to the server: `ios`, `android`, or `null` where
/// remote flags don't apply (web, desktop), which then never fetches and
/// keeps every remote flag off.
final featureFlagsPlatformProvider = Provider<String?>((ref) {
  if (kIsWeb) return null;
  return switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'ios',
    TargetPlatform.android => 'android',
    _ => null,
  };
});

/// Reads this app's build number (`CFBundleVersion` / `versionCode`);
/// `null` when it can't be read. Override in tests.
final appBuildNumberProvider = Provider<Future<int?> Function()>(
  (ref) => () async {
    final info = await PackageInfo.fromPlatform();
    return int.tryParse(info.buildNumber.trim());
  },
);

/// The cache owner for the auth state: the user id signed in,
/// [FeatureFlagsCache.anonymousOwner] signed out, `null` while the session
/// is being read. Only changes when the user changes (not on token
/// refreshes).
final _flagsOwnerProvider = Provider<String?>(
  (ref) => ref.watch(
    authControllerProvider.select(
      (s) => switch (s) {
        SignedIn(:final session) => session.user.id,
        SignedOut() => FeatureFlagsCache.anonymousOwner,
        AuthUnknown() => null,
      },
    ),
  ),
);

/// The remote flags of the current account (`null` = none known: off).
///
/// * The cached answer of the account is the state at once (synchronously),
///   so the app never waits for the network to start.
/// * Fetches when the account is known (app start), on every user change
///   (sign-in, sign-out, another account), and on app resume at most once
///   per [resumeInterval] ([onResume]).
/// * A user change drops the previous account's value at once; an answer
///   that arrives for a previous account (or after a newer request) is
///   ignored.
/// * Any failure (offline, timeout, 4xx/5xx, malformed answer) keeps the
///   current value silently.
class FeatureFlagsController extends Notifier<RemoteFlags?> {
  /// Minimum time between two resume fetches.
  static const resumeInterval = Duration(minutes: 5);

  String? _owner;
  DateTime? _lastFetch;
  int _requests = 0;

  FeatureFlagsCache get _cache => ref.read(featureFlagsCacheProvider);

  @override
  RemoteFlags? build() {
    if (ref.watch(featureFlagsPlatformProvider) == null) return null;
    final owner = ref.watch(_flagsOwnerProvider);
    _owner = owner;
    if (owner == null) return null;
    unawaited(Future.microtask(() => _fetch(owner)));
    return _cache.read(owner);
  }

  /// The app came back to the foreground: fetches unless the last fetch was
  /// less than [resumeInterval] ago.
  Future<void> onResume() async {
    final owner = _owner;
    if (owner == null) return;
    final last = _lastFetch;
    final now = ref.read(clockProvider)();
    if (last != null && now.difference(last) < resumeInterval) return;
    await _fetch(owner);
  }

  Future<void> _fetch(String owner) async {
    if (!ref.mounted || owner != _owner) return;
    final platform = ref.read(featureFlagsPlatformProvider);
    if (platform == null) return;
    final request = ++_requests;
    _lastFetch = ref.read(clockProvider)();
    try {
      // A previous account's value must not survive on disk either.
      await _cache.claim(owner);
      final build = await ref.read(appBuildNumberProvider)();
      if (build == null) return;
      final flags = await ref
          .read(featureFlagsApiProvider)
          .fetch(platform: platform, build: build);
      if (!ref.mounted || owner != _owner || request != _requests) return;
      await _cache.save(owner, flags);
      if (!ref.mounted || owner != _owner || request != _requests) return;
      state = flags;
    } on Object catch (e) {
      // Offline, server error, bad JSON: keep the current value.
      developer.log(
        'Feature flags not refreshed: ${e.runtimeType}',
        name: 'FeatureFlags',
      );
    }
  }
}

/// The remote flags of the current account; see [FeatureFlagsController].
final featureFlagsControllerProvider =
    NotifierProvider<FeatureFlagsController, RemoteFlags?>(
      FeatureFlagsController.new,
    );
