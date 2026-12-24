import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:habit_quest/features/ads/ad_placement.dart';
import 'package:habit_quest/features/ads/ad_service.dart';
import 'package:habit_quest/features/ads/ad_slot.dart';

/// What the fake rewarded ad does when shown.
enum FakeRewardedOutcome {
  /// The user watched to the end: the reward is earned.
  earned,

  /// The user closed it before the reward.
  closedEarly,

  /// No ad (no fill, no consent).
  noFill,
}

/// Renders a fixed-size placeholder in an [AdFrame] for every placement,
/// so widget tests can see where ads would go, and fakes rewarded ads.
class FakeAdService implements AdService {
  int initializeCalls = 0;
  int showPrivacyOptionsCalls = 0;
  int resetConsentCalls = 0;
  int loadRewardedCalls = 0;
  int showRewardedCalls = 0;
  bool privacyRequired;
  @override
  final bool managesConsent;

  /// What [consentRequired] answers (UMP's region verdict).
  bool? umpConsentRequired;

  /// What the next [showRewarded] does.
  FakeRewardedOutcome rewardedOutcome;

  FakeAdService({
    this.privacyRequired = false,
    this.managesConsent = false,
    this.umpConsentRequired,
    this.rewardedOutcome = FakeRewardedOutcome.earned,
  });

  @override
  Future<bool> privacyOptionsRequired() async => privacyRequired;

  @override
  Future<bool?> consentRequired() async => umpConsentRequired;

  @override
  Future<void> showPrivacyOptions() async => showPrivacyOptionsCalls++;

  @override
  Future<void> resetConsent() async => resetConsentCalls++;

  @override
  Future<void> initialize() async => initializeCalls++;

  @override
  Future<bool> loadRewarded() async {
    loadRewardedCalls++;
    return rewardedOutcome != FakeRewardedOutcome.noFill;
  }

  @override
  Future<bool> showRewarded({
    required void Function(AdReward reward) onReward,
  }) async {
    showRewardedCalls++;
    if (rewardedOutcome != FakeRewardedOutcome.earned) return false;
    onReward(const AdReward(type: 'day_pass', amount: 1));
    return true;
  }

  @override
  Widget buildAd(BuildContext context, AdPlacement placement) => AdFrame(
    gapAbove: adGapAbove(placement),
    child: SizedBox(
      key: ValueKey('fake-ad-${placement.name}'),
      height: 50,
      child: const ColoredBox(color: Colors.amber),
    ),
  );
}

/// Overrides [adServiceProvider] with a [FakeAdService].
Override fakeAdsOverride([FakeAdService? fake]) =>
    adServiceProvider.overrideWithValue(fake ?? FakeAdService());
