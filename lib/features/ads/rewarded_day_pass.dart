import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/feature_flags.dart';
import '../entitlements/day_pass.dart';
import 'ad_service.dart';

/// Whether an opt-in "watch an ad for a day pass" offer may be shown:
/// `FeatureFlags.rewardedAds` (OFF by default) AND ads are visible for this
/// account and build ([adsVisibleProvider]: free plan, `ADS_ENABLED`).
final rewardedAdsAvailableProvider = Provider<bool>(
  (ref) =>
      ref.watch(featureFlagsProvider).rewardedAds &&
      ref.watch(adsVisibleProvider),
);

/// Opt-in rewarded ad → local day pass. No screen uses it yet (there is no
/// Plus-only feature); a future one offers it like this:
///
/// ```dart
/// final pass = ref.read(rewardedDayPassProvider);
/// if (pass.available) {
///   // Only after the user tapped "Watch an ad to unlock for a day".
///   final until = await pass.unlock(DayPassFeature.forecast);
///   if (until == null) { /* no ad, or closed early: say so calmly */ }
/// }
/// ```
///
/// and checks `ref.read(dayPassStoreProvider).isUnlocked(key)` to open it.
class RewardedDayPass {
  final bool available;
  final AdService ads;
  final DayPassStore store;

  const RewardedDayPass({
    required this.available,
    required this.ads,
    required this.store,
  });

  /// Preloads an ad, e.g. when the offer comes into view.
  Future<bool> preload() async => available && await ads.loadRewarded();

  /// Shows a rewarded ad and, once the reward is earned, unlocks
  /// [featureKey] for [length]. Returns the new end, or `null` when the
  /// offer is unavailable, no ad could be shown or it was closed early.
  Future<DateTime?> unlock(
    String featureKey, {
    Duration length = DayPassStore.defaultLength,
  }) async {
    if (!available) return null;
    Future<DateTime>? granted;
    final earned = await ads.showRewarded(
      onReward: (_) => granted ??= store.grant(featureKey, length: length),
    );
    if (!earned || granted == null) return null;
    return granted;
  }
}

final rewardedDayPassProvider = Provider<RewardedDayPass>(
  (ref) => RewardedDayPass(
    available: ref.watch(rewardedAdsAvailableProvider),
    ads: ref.watch(adServiceProvider),
    store: ref.watch(dayPassStoreProvider),
  ),
);
