import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/core/router/app_routes.dart';
import 'package:habit_quest/data/remote/fake_quotes_api.dart';
import 'package:habit_quest/data/repositories/in_memory_habit_repository.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/auth/auth_providers.dart';
import 'package:habit_quest/features/entitlements/entitlements.dart';
import 'package:habit_quest/features/feature_flags/feature_flags_controller.dart';
import 'package:habit_quest/features/plus/fake_purchases_service.dart';
import 'package:habit_quest/features/plus/plus_models.dart';
import 'package:habit_quest/features/plus/plus_status.dart';
import 'package:habit_quest/features/plus/purchases_service.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';
import 'package:habit_quest/features/widgets_bridge/widget_bridge.dart';
import 'package:habit_quest/features/widgets_bridge/widget_constants.dart';
import 'package:habit_quest/features/widgets_bridge/widget_snapshot.dart';
import 'package:habit_quest/features/widgets_bridge/widget_store.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';
import 'fake_feature_flags_api.dart';

/// Regression tests for #84: the paywall switched on and off LIVE from the
/// server (no restart, no new build), through the real wiring of main.dart
/// (remoteFeatureFlagsProvider follows the controller).

const _paywallOn = RemoteFlags(paywall: true);

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

List<Override> _remoteWiring(
  FakeFeatureFlagsApi api,
  DateTime Function() now,
) => [
  featureFlagsApiProvider.overrideWithValue(api),
  featureFlagsCacheProvider.overrideWithValue(
    FeatureFlagsCache(MemoryStringStore()),
  ),
  featureFlagsPlatformProvider.overrideWithValue('ios'),
  appBuildNumberProvider.overrideWithValue(() async => 10),
  buildFeatureFlagsProvider.overrideWithValue(FeatureFlags.releaseA),
  remoteFlagDefinesProvider.overrideWithValue(RemoteFlagDefines.none),
  remoteFeatureFlagsProvider.overrideWith(
    (ref) => ref.watch(featureFlagsControllerProvider),
  ),
  plusStatusCacheProvider.overrideWithValue(
    PlusStatusCache(MemoryStringStore()),
  ),
];

void main() {
  group('paywall flipped live', () {
    late DateTime now;
    late FakeFeatureFlagsApi api;
    late MemoryWidgetStore store;

    ProviderContainer container({FakePurchasesService? purchases}) {
      now = DateTime(2027, 1, 5, 9);
      api = FakeFeatureFlagsApi();
      store = MemoryWidgetStore();
      final c = ProviderContainer(
        overrides: [
          ...signedInOverrides(),
          ..._remoteWiring(api, () => now),
          clockProvider.overrideWithValue(() => now),
          purchasesServiceProvider.overrideWithValue(
            purchases ?? FakePurchasesService(),
          ),
          habitRepositoryProvider.overrideWithValue(
            InMemoryHabitRepository(habits: [habit(id: 'a')]),
          ),
          quotesApiProvider.overrideWithValue(FakeQuotesApi(now: () => now)),
          widgetStoreProvider.overrideWithValue(store),
          projectRepositoryProvider.overrideWithValue(
            InMemoryProjectRepository(),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.listen(featureFlagsControllerProvider, (_, _) {});
      c.listen(plusControllerProvider, (_, _) {});
      return c;
    }

    /// The server changes its answer; the app picks it up on resume.
    Future<void> serverSays(ProviderContainer c, RemoteFlags flags) async {
      api.answer = flags;
      now = now.add(FeatureFlagsController.resumeInterval);
      await c.read(featureFlagsControllerProvider.notifier).onResume();
      await _settle();
    }

    Future<WidgetBridge> startBridge(ProviderContainer c) async {
      // WidgetBridgeBootstrap listens to it for the whole app run.
      c.listen(widgetBridgeProvider, (_, _) {});
      final bridge = c.read(widgetBridgeProvider)!;
      c.listen(dueTodayProvider, (_, _) {});
      c.listen(completionsProvider, (_, _) {});
      c.listen(projectsDataProvider, (_, _) {});
      await _settle();
      await bridge.start();
      await _settle();
      return bridge;
    }

    WidgetSnapshot stored() =>
        WidgetSnapshot.tryDecode(store.data[WidgetConstants.snapshotKey])!;

    test('on: one-project limit and locked widgets; off undoes both', () async {
      final c = container();
      await startBridge(c);
      expect(c.read(featureFlagsProvider).paywall, isFalse);
      expect(c.read(entitlementsProvider).canAddActiveProject(1), isTrue);
      expect(c.read(plusOfferedProvider), isFalse);
      expect(stored().isLocked, isFalse);

      final bridge = c.read(widgetBridgeProvider);
      await serverSays(c, _paywallOn);
      // The same bridge (WidgetBridgeBootstrap holds it): a flag flip must
      // not rebuild it.
      expect(identical(c.read(widgetBridgeProvider), bridge), isTrue);
      expect(c.read(plusOfferedProvider), isTrue);
      expect(c.read(entitlementsProvider), Entitlements.free);
      expect(c.read(entitlementsProvider).canAddActiveProject(1), isFalse);
      expect(stored().isLocked, isTrue);

      await serverSays(c, RemoteFlags.off);
      expect(c.read(plusOfferedProvider), isFalse);
      expect(c.read(entitlementsProvider).canAddActiveProject(1), isTrue);
      expect(stored().isLocked, isFalse);
    });

    test('a subscriber keeps Plus with paywall off', () async {
      final c = container(
        purchases: FakePurchasesService(
          customer: const PlusCustomer(plusActive: true),
        ),
      );
      await startBridge(c);
      await serverSays(c, _paywallOn);
      expect(c.read(entitlementsProvider), Entitlements.plus);

      await serverSays(c, RemoteFlags.off);
      expect(c.read(featureFlagsProvider).paywall, isFalse);
      expect(c.read(entitlementsProvider), Entitlements.plus);
      expect(c.read(entitlementsProvider).canAddActiveProject(5), isTrue);
      expect(c.read(entitlementsProvider).showAds, isFalse);
      expect(stored().isLocked, isFalse);
    });

    test('no RevenueCat key: the server flag limits nobody', () async {
      final c = container(purchases: FakePurchasesService(available: false));
      await startBridge(c);
      await serverSays(c, _paywallOn);
      expect(c.read(featureFlagsProvider).paywall, isTrue);
      expect(c.read(plusOfferedProvider), isFalse);
      expect(c.read(entitlementsProvider).canAddActiveProject(3), isTrue);
      expect(stored().isLocked, isFalse);
    });
  });

  testWidgets('the Settings Plus entry appears and disappears live', (
    tester,
  ) async {
    var now = DateTime(2027, 1, 5, 9);
    final api = FakeFeatureFlagsApi();
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = await pumpHabitQuestApp(
      tester,
      initialLocation: AppRoutes.settings,
      clock: () => now,
      overrides: [
        ..._remoteWiring(api, () => now),
        purchasesServiceProvider.overrideWithValue(
          FakePurchasesService(offeringResult: samplePlusOffering),
        ),
        badDayQuietOverride(),
      ],
    );
    c.listen(featureFlagsControllerProvider, (_, _) {});
    c.listen(plusControllerProvider, (_, _) {});
    await tester.pumpAndSettle();
    final entry = find.byKey(const ValueKey('settings-plus'));
    expect(entry, findsNothing);

    Future<void> serverSays(RemoteFlags flags) async {
      api.answer = flags;
      now = now.add(FeatureFlagsController.resumeInterval);
      await c.read(featureFlagsControllerProvider.notifier).onResume();
      await tester.pumpAndSettle();
    }

    await serverSays(_paywallOn);
    expect(entry, findsOneWidget);
    await serverSays(RemoteFlags.off);
    expect(entry, findsNothing);
  });
}
