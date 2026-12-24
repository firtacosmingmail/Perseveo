import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/config/env.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/ads/ad_config.dart';
import 'package:habit_quest/features/ads/rewarded_day_pass.dart';
import 'package:habit_quest/features/entitlements/day_pass.dart';
import 'package:habit_quest/features/entitlements/entitlements.dart';

import '../../helpers/fake_ad_service.dart';
import '../focus/focus_test_helpers.dart' show FakeClock;

const _paid = Entitlements(
  plan: Plan.plus,
  maxActiveProjects: null,
  aiBreakdown: true,
  aiReview: true,
  showAds: false,
);

void main() {
  late FakeClock clock;
  late MemoryStringStore backing;
  late DayPassStore store;

  setUp(() {
    clock = FakeClock(DateTime(2026, 12, 24, 10));
    backing = MemoryStringStore();
    store = DayPassStore(backing, clock: clock.call);
  });

  group('DayPassStore', () {
    test('locked until granted; a grant lasts 24 hours', () async {
      expect(store.isUnlocked(DayPassFeature.forecast), isFalse);
      expect(store.unlockedUntil(DayPassFeature.forecast), isNull);

      final until = await store.grant(DayPassFeature.forecast);
      expect(until, DateTime(2026, 12, 25, 10));
      expect(store.isUnlocked(DayPassFeature.forecast), isTrue);
      expect(store.isUnlocked(DayPassFeature.printableWeek), isFalse);
      expect(store.unlockedFeaturesUntil, {
        DayPassFeature.forecast: DateTime(2026, 12, 25, 10),
      });

      clock.advance(const Duration(hours: 23, minutes: 59));
      expect(store.isUnlocked(DayPassFeature.forecast), isTrue);
      clock.advance(const Duration(minutes: 1));
      expect(store.isUnlocked(DayPassFeature.forecast), isFalse);
      expect(store.unlockedFeaturesUntil, isEmpty);
    });

    test('stored locally: a new store on the same box still sees it', () async {
      await store.grant(DayPassFeature.printableWeek);
      final again = DayPassStore(backing, clock: clock.call);
      expect(again.isUnlocked(DayPassFeature.printableWeek), isTrue);
    });

    test('a new grant extends from now but never shortens a pass', () async {
      await store.grant(DayPassFeature.forecast, length: const Duration(days: 3));
      clock.advance(const Duration(hours: 1));
      final until = await store.grant(DayPassFeature.forecast);
      expect(until, DateTime(2026, 12, 27, 10));

      clock.advance(const Duration(days: 3));
      final next = await store.grant(DayPassFeature.forecast);
      expect(next, clock.now.add(DayPassStore.defaultLength));
    });

    test('pruneExpired forgets only expired passes; bad values are '
        'locked', () async {
      await store.grant(DayPassFeature.forecast, length: const Duration(hours: 1));
      await store.grant(DayPassFeature.printableWeek);
      await backing.put('broken', 'not a date');
      expect(store.isUnlocked('broken'), isFalse);
      clock.advance(const Duration(hours: 2));
      await store.pruneExpired();
      expect(backing.keys, [DayPassFeature.printableWeek]);
    });
  });

  group('RewardedDayPass (fake rewarded service)', () {
    ProviderContainer container({
      FakeAdService? ads,
      FeatureFlags flags = const FeatureFlags(rewardedAds: true),
      List extra = const [],
    }) {
      final c = ProviderContainer(
        overrides: [
          fakeAdsOverride(ads),
          featureFlagsProvider.overrideWithValue(flags),
          dayPassStoreProvider.overrideWithValue(store),
          ...extra,
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('flag off by default: unavailable, no ad requested', () async {
      expect(FeatureFlags.releaseA.rewardedAds, isFalse);
      expect(FeatureFlags.resolve().rewardedAds, isFalse);
      final ads = FakeAdService();
      final c = container(ads: ads, flags: FeatureFlags.releaseA);
      final pass = c.read(rewardedDayPassProvider);
      expect(pass.available, isFalse);
      expect(await pass.preload(), isFalse);
      expect(await pass.unlock(DayPassFeature.forecast), isNull);
      expect(ads.loadRewardedCalls, 0);
      expect(ads.showRewardedCalls, 0);
    });

    test('paid plan or ADS_ENABLED=false: unavailable', () {
      expect(
        container(
          extra: [entitlementsProvider.overrideWithValue(_paid)],
        ).read(rewardedAdsAvailableProvider),
        isFalse,
      );
      expect(
        container(
          extra: [
            adConfigProvider.overrideWithValue(
              const AdConfig(enabled: false, ids: admobTestIds),
            ),
          ],
        ).read(rewardedAdsAvailableProvider),
        isFalse,
      );
    });

    test('reward earned: the feature unlocks for a day', () async {
      final ads = FakeAdService();
      final pass = container(ads: ads).read(rewardedDayPassProvider);
      expect(pass.available, isTrue);
      expect(await pass.preload(), isTrue);
      final until = await pass.unlock(DayPassFeature.forecast);
      expect(until, DateTime(2026, 12, 25, 10));
      expect(store.isUnlocked(DayPassFeature.forecast), isTrue);
      expect(ads.showRewardedCalls, 1);
    });

    test('closed early or no fill: nothing unlocks', () async {
      for (final outcome in [
        FakeRewardedOutcome.closedEarly,
        FakeRewardedOutcome.noFill,
      ]) {
        final ads = FakeAdService(rewardedOutcome: outcome);
        final pass = container(ads: ads).read(rewardedDayPassProvider);
        expect(await pass.unlock(DayPassFeature.forecast), isNull);
        expect(store.isUnlocked(DayPassFeature.forecast), isFalse);
      }
    });
  });
}
