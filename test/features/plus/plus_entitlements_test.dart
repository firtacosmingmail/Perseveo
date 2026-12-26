import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/ads/ad_placement.dart';
import 'package:habit_quest/features/ads/ad_service.dart';
import 'package:habit_quest/features/ads/ad_slot.dart';
import 'package:habit_quest/features/ads/ads_bootstrap.dart';
import 'package:habit_quest/features/plus/plus_bootstrap.dart';
import 'package:habit_quest/features/auth/auth_providers.dart';
import 'package:habit_quest/features/auth/oauth/fake_oauth_sign_in.dart';
import 'package:habit_quest/features/entitlements/day_pass.dart';
import 'package:habit_quest/features/entitlements/entitlements.dart';
import 'package:habit_quest/features/plus/fake_purchases_service.dart';
import 'package:habit_quest/features/plus/plus_models.dart';
import 'package:habit_quest/features/plus/plus_status.dart';
import 'package:habit_quest/features/plus/purchases_service.dart';

import '../../helpers/fake_ad_service.dart';
import '../../helpers/test_app.dart';

final _now = DateTime(2027, 3, 10, 9);
const _paywallOn = FeatureFlags(paywall: true);

ProviderContainer _container(
  FakePurchasesService service, {
  PlusStatusCache? cache,
  FeatureFlags flags = _paywallOn,
  List<Override> extra = const [],
}) {
  final c = ProviderContainer(
    overrides: [
      ...signedInOverrides(),
      oauthSignInProvider.overrideWithValue(FakeOAuthSignIn()),
      purchasesServiceProvider.overrideWithValue(service),
      plusStatusCacheProvider.overrideWithValue(
        cache ?? PlusStatusCache(MemoryStringStore()),
      ),
      featureFlagsProvider.overrideWithValue(flags),
      clockProvider.overrideWithValue(() => _now),
      ...extra,
    ],
  );
  addTearDown(c.dispose);
  // Keep the controller alive (PlusBootstrap does this in the app).
  c.listen(plusControllerProvider, (_, _) {});
  return c;
}

/// Lets the controller's start-up microtasks (configure, logIn) finish.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('entitlementsFor (pure mapping)', () {
    test('plus active → Plus, whatever the flag', () {
      for (final flag in [true, false]) {
        expect(
          entitlementsFor(
            plusActive: true,
            paywallEnabled: flag,
            purchasesAvailable: true,
          ),
          Entitlements.plus,
        );
      }
    });

    test('free with Plus for sale → one project, ads', () {
      expect(
        entitlementsFor(
          plusActive: false,
          paywallEnabled: true,
          purchasesAvailable: true,
        ),
        Entitlements.free,
      );
    });

    test('flag off or no purchases → no limit (nobody is blocked)', () {
      expect(
        entitlementsFor(
          plusActive: false,
          paywallEnabled: false,
          purchasesAvailable: true,
        ),
        Entitlements.freeWithoutPlus,
      );
      expect(
        entitlementsFor(
          plusActive: false,
          paywallEnabled: true,
          purchasesAvailable: false,
        ),
        Entitlements.freeWithoutPlus,
      );
    });
  });

  group('entitlementsProvider from RevenueCat customer info', () {
    test('free account: free plan, ads, one project', () async {
      final service = FakePurchasesService();
      final c = _container(service);
      await _settle();
      expect(c.read(entitlementsProvider), Entitlements.free);
      expect(c.read(entitlementsProvider).maxActiveProjects, 1);
      expect(c.read(adsVisibleProvider), isTrue);
    });

    test('plus active: unlimited projects, no ads', () async {
      final service = FakePurchasesService(
        customer: const PlusCustomer(plusActive: true),
      );
      final c = _container(service);
      await _settle();
      expect(c.read(entitlementsProvider), Entitlements.plus);
      expect(c.read(entitlementsProvider).maxActiveProjects, isNull);
      expect(c.read(adsVisibleProvider), isFalse);
      expect(c.read(plusControllerProvider).source, PlusSource.live);
    });

    test('free trial counts as Plus', () async {
      final service = FakePurchasesService(
        customer: PlusCustomer(
          plusActive: true,
          inTrial: true,
          expiresAt: _now.add(const Duration(days: 10)),
        ),
      );
      final c = _container(service);
      await _settle();
      expect(c.read(entitlementsProvider).plan, Plan.plus);
      expect(c.read(plusControllerProvider).customer.inTrial, isTrue);
    });

    test('expired subscription (entitlement inactive): free', () async {
      final service = FakePurchasesService(
        customer: PlusCustomer(
          plusActive: false,
          expiresAt: _now.subtract(const Duration(days: 1)),
        ),
      );
      final c = _container(service);
      await _settle();
      expect(c.read(entitlementsProvider), Entitlements.free);
    });

    test('live updates through the customer-info listener', () async {
      final service = FakePurchasesService();
      final c = _container(service);
      await _settle();
      expect(c.read(entitlementsProvider).plan, Plan.free);

      service.emit(const PlusCustomer(plusActive: true));
      await _settle();
      expect(c.read(entitlementsProvider).plan, Plan.plus);
      expect(c.read(adsVisibleProvider), isFalse);

      // Expired / cancelled at period end.
      service.emit(PlusCustomer.free);
      await _settle();
      expect(c.read(entitlementsProvider).plan, Plan.free);
      expect(c.read(adsVisibleProvider), isTrue);
    });

    test('logs in with the Supabase user id (never an email)', () async {
      final service = FakePurchasesService();
      _container(service);
      await _settle();
      expect(service.configuredAs, contains('test-user'));
      expect(service.loggedIn, ['test-user']);
      for (final id in [...service.loggedIn, ...service.configuredAs]) {
        expect(id, isNot(contains('@')));
      }
    });

    test('sign-out logs RevenueCat out and back to free', () async {
      final service = FakePurchasesService(
        customer: const PlusCustomer(plusActive: true),
      );
      final c = _container(service);
      await _settle();
      expect(c.read(entitlementsProvider).plan, Plan.plus);

      await c.read(authControllerProvider.notifier).logout();
      await _settle();
      expect(service.logOuts, 1);
      expect(c.read(entitlementsProvider).plan, Plan.free);
    });

    test('account deletion (signed out after deletion) logs out too', () async {
      final service = FakePurchasesService();
      final c = _container(service);
      await _settle();
      await c
          .read(authControllerProvider.notifier)
          .signOutAfterAccountDeletion();
      await _settle();
      expect(service.logOuts, 1);
    });
  });

  group('offline start (cached last-known state)', () {
    test('a cached subscriber stays on Plus when RevenueCat is offline', () async {
      final store = MemoryStringStore();
      final cache = PlusStatusCache(store);
      await cache.write(
        'test-user',
        PlusCustomer(
          plusActive: true,
          expiresAt: _now.add(const Duration(days: 20)),
        ),
      );
      final service = FakePurchasesService()..customerError = 'network_error';
      // logIn answers from the SDK; make it fail like an offline device.
      final offline = _OfflinePurchases(service);
      final c = ProviderContainer(
        overrides: [
          ...signedInOverrides(),
          purchasesServiceProvider.overrideWithValue(offline),
          plusStatusCacheProvider.overrideWithValue(cache),
          featureFlagsProvider.overrideWithValue(_paywallOn),
          clockProvider.overrideWithValue(() => _now),
        ],
      );
      addTearDown(c.dispose);
      c.listen(plusControllerProvider, (_, _) {});
      expect(c.read(plusControllerProvider).source, PlusSource.cache);
      expect(c.read(entitlementsProvider).plan, Plan.plus);
      await _settle();
      // Still Plus after the failed refresh.
      expect(c.read(entitlementsProvider).plan, Plan.plus);
      expect(c.read(adsVisibleProvider), isFalse);
    });

    test('a live answer is cached for the next start', () async {
      final cache = PlusStatusCache(MemoryStringStore());
      final service = FakePurchasesService(
        customer: const PlusCustomer(plusActive: true, inTrial: true),
      );
      _container(service, cache: cache);
      await _settle();
      expect(cache.read('test-user', _now)?.plusActive, isTrue);
      expect(cache.read('test-user', _now)?.inTrial, isTrue);
      expect(cache.read('someone-else', _now), isNull);
    });

    test('a cached period long over reads as free (grace of 3 days)', () async {
      final cache = PlusStatusCache(MemoryStringStore());
      final end = _now.subtract(const Duration(days: 2));
      await cache.write(
        'test-user',
        PlusCustomer(plusActive: true, expiresAt: end),
      );
      expect(cache.read('test-user', _now)?.plusActive, isTrue);
      expect(
        cache.read('test-user', end.add(const Duration(days: 4)))?.plusActive,
        isFalse,
      );
    });
  });

  test('no purchases in this build: free, never reads the auth state', () {
    final c = ProviderContainer(
      overrides: [
        purchasesServiceProvider.overrideWithValue(
          const NoopPurchasesService(),
        ),
        featureFlagsProvider.overrideWithValue(_paywallOn),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(plusControllerProvider), PlusState.unknown);
    expect(c.read(entitlementsProvider), Entitlements.freeWithoutPlus);
    expect(c.read(plusOfferedProvider), isFalse);
  });

  testWidgets('ads hidden for Plus: no ad slot, no consent prompt', (
    tester,
  ) async {
    Future<FakeAdService> pump(PlusCustomer customer) async {
      final fake = FakeAdService();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            ...signedInOverrides(),
            fakeAdsOverride(fake),
            purchasesServiceProvider.overrideWithValue(
              FakePurchasesService(customer: customer),
            ),
            featureFlagsProvider.overrideWithValue(_paywallOn),
          ],
          child: const MaterialApp(
            home: PlusBootstrap(
              child: AdsBootstrap(
                child: Scaffold(
                  body: AdSlot(placement: AdPlacement.habitsList),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return fake;
    }

    final ad = find.byKey(const ValueKey('fake-ad-habitsList'));
    await pump(PlusCustomer.free);
    expect(ad, findsOneWidget);
    await pump(const PlusCustomer(plusActive: true));
    expect(ad, findsNothing);
  });

  test('the rewarded day pass hook still works next to the plan', () async {
    final c = _container(FakePurchasesService());
    await _settle();
    final passes = c.read(dayPassStoreProvider);
    bool canUse() =>
        c.read(entitlementsProvider).plan != Plan.free ||
        passes.isUnlocked(DayPassFeature.forecast);
    expect(canUse(), isFalse);
    await passes.grant(DayPassFeature.forecast);
    expect(canUse(), isTrue);
  });
}

/// A service whose SDK calls fail like an offline device.
class _OfflinePurchases extends FakePurchasesService {
  _OfflinePurchases(FakePurchasesService base) : super(customer: base.current);

  @override
  Future<PlusCustomer> logIn(String userId) async =>
      throw const PurchasesException('network_error');
}
