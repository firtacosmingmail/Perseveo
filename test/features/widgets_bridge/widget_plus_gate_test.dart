import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/data/models/completion_log.dart';
import 'package:habit_quest/data/remote/fake_auth_api.dart';
import 'package:habit_quest/data/remote/fake_quotes_api.dart';
import 'package:habit_quest/data/repositories/in_memory_habit_repository.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/auth/auth_providers.dart';
import 'package:habit_quest/features/auth/session_store.dart';
import 'package:habit_quest/features/plus/fake_purchases_service.dart';
import 'package:habit_quest/features/plus/plus_models.dart';
import 'package:habit_quest/features/plus/plus_status.dart';
import 'package:habit_quest/features/plus/purchases_service.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';
import 'package:habit_quest/features/quotes/quotes_providers.dart';
import 'package:habit_quest/features/widgets_bridge/widget_bridge.dart';
import 'package:habit_quest/features/widgets_bridge/widget_constants.dart';
import 'package:habit_quest/features/widgets_bridge/widget_snapshot.dart';
import 'package:habit_quest/features/widgets_bridge/widget_store.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/test_app.dart';

Future<void> settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

const _paywallOn = FeatureFlags(paywall: true);
const _paywallOff = FeatureFlags(paywall: false);

void main() {
  final now = DateTime(2026, 10, 17, 9);

  group('widgetsLockedFor (the rule, docs/WIDGETS.md "Plus gate")', () {
    test('flag off / no purchases → unlocked, whatever the plan', () {
      expect(widgetsLockedFor(plusOffered: false, plus: false), isFalse);
      expect(widgetsLockedFor(plusOffered: false, plus: true), isFalse);
    });
    test('can sell + free → locked', () {
      expect(widgetsLockedFor(plusOffered: true, plus: false), isTrue);
    });
    test('can sell + Plus (trial included) → unlocked', () {
      expect(widgetsLockedFor(plusOffered: true, plus: true), isFalse);
    });
  });

  group('snapshot v5 plan fields', () {
    WidgetSnapshot build({
      required bool signedIn,
      bool plus = false,
      bool plusOffered = false,
    }) => buildWidgetSnapshot(
      signedIn: signedIn,
      today: now,
      dueToday: [habit(id: 'a')],
      log: const CompletionLog.empty(),
      plus: plus,
      plusOffered: plusOffered,
      now: now,
    );

    test('missing field (an older snapshot) → NOT locked', () {
      final old = build(signedIn: true).toJson()
        ..remove('plus')
        ..remove('plusOffered')
        ..remove('widgetsLocked')
        ..['version'] = 4;
      final s = WidgetSnapshot.tryDecode(jsonEncode(old))!;
      expect(s.widgetsLocked, isNull);
      expect(s.isLocked, isFalse);
      expect(s.version, 4);
    });

    test('writes plus / plusOffered / widgetsLocked and round-trips', () {
      final s = build(signedIn: true, plusOffered: true);
      final json = jsonDecode(s.encode()) as Map<String, dynamic>;
      expect(json['version'], 5);
      expect(json['plus'], false);
      expect(json['plusOffered'], true);
      expect(json['widgetsLocked'], true);
      final back = WidgetSnapshot.tryDecode(s.encode())!;
      expect(back.isLocked, isTrue);
      expect(back.sameContentAs(s), isTrue);
    });

    test('Plus → unlocked; flag off → unlocked', () {
      expect(build(signedIn: true, plus: true, plusOffered: true).isLocked,
          isFalse);
      expect(build(signedIn: true).isLocked, isFalse);
    });

    test('signed out: locked only when the build can sell Plus', () {
      expect(build(signedIn: false, plusOffered: true).isLocked, isTrue);
      expect(build(signedIn: false).isLocked, isFalse);
      // "plus" never survives a sign-out.
      expect(build(signedIn: false, plus: true, plusOffered: true).plus,
          isFalse);
    });

    test('a widget check-off or roll-over keeps the gate', () {
      final s = build(signedIn: true, plusOffered: true);
      expect(s.rolledOverTo('2026-10-18').isLocked, isTrue);
      expect(s.copyWith(habits: const []).isLocked, isTrue);
    });
  });

  group('bridge', () {
    late MemoryWidgetStore store;

    ProviderContainer container({
      required FeatureFlags flags,
      required FakePurchasesService purchases,
      bool signedIn = true,
    }) {
      store = MemoryWidgetStore();
      final c = ProviderContainer(
        overrides: [
          if (signedIn)
            ...signedInOverrides()
          else ...[
            authApiProvider.overrideWithValue(FakeAuthApi()),
            sessionStoreProvider.overrideWithValue(InMemorySessionStore()),
          ],
          habitRepositoryProvider.overrideWithValue(
            InMemoryHabitRepository(habits: [habit(id: 'a')]),
          ),
          clockProvider.overrideWithValue(() => now),
          quotesApiProvider.overrideWithValue(FakeQuotesApi(now: () => now)),
          widgetStoreProvider.overrideWithValue(store),
          projectRepositoryProvider.overrideWithValue(
            InMemoryProjectRepository(),
          ),
          featureFlagsProvider.overrideWithValue(flags),
          purchasesServiceProvider.overrideWithValue(purchases),
          plusStatusCacheProvider.overrideWithValue(
            PlusStatusCache(MemoryStringStore()),
          ),
        ],
      );
      addTearDown(c.dispose);
      c.listen(plusControllerProvider, (_, _) {});
      return c;
    }

    Future<WidgetBridge> started(ProviderContainer c) async {
      final bridge = c.read(widgetBridgeProvider)!;
      c.listen(dueTodayProvider, (_, _) {});
      c.listen(completionsProvider, (_, _) {});
      c.listen(projectsDataProvider, (_, _) {});
      await settle();
      await bridge.start();
      await settle();
      return bridge;
    }

    WidgetSnapshot stored() =>
        WidgetSnapshot.tryDecode(store.data[WidgetConstants.snapshotKey])!;

    test('flag off (today\'s builds): a free user is never locked', () async {
      final c = container(
        flags: _paywallOff,
        purchases: FakePurchasesService(),
      );
      await started(c);
      expect(stored().isLocked, isFalse);
      expect(stored().plusOffered, isFalse);
    });

    test('no purchases (no key, web): a free user is never locked', () async {
      final c = container(
        flags: _paywallOn,
        purchases: FakePurchasesService(available: false),
      );
      await started(c);
      expect(stored().isLocked, isFalse);
    });

    test('can sell + free → locked', () async {
      final c = container(flags: _paywallOn, purchases: FakePurchasesService());
      await started(c);
      expect(stored().isLocked, isTrue);
      expect(stored().plus, isFalse);
    });

    test('can sell + Plus → unlocked; trial too', () async {
      for (final customer in const [
        PlusCustomer(plusActive: true),
        PlusCustomer(plusActive: true, inTrial: true),
      ]) {
        final c = container(
          flags: _paywallOn,
          purchases: FakePurchasesService(customer: customer),
        );
        await started(c);
        expect(stored().isLocked, isFalse, reason: '$customer');
        expect(stored().plus, isTrue);
      }
    });

    test('signed out: locked when the build can sell, else not', () async {
      var c = container(
        flags: _paywallOn,
        purchases: FakePurchasesService(),
        signedIn: false,
      );
      await started(c);
      expect(stored().state, WidgetSnapshotState.signedOut);
      expect(stored().isLocked, isTrue);

      c = container(
        flags: _paywallOff,
        purchases: FakePurchasesService(),
        signedIn: false,
      );
      await started(c);
      expect(stored().isLocked, isFalse);
    });

    test('an entitlement change rewrites the snapshot and redraws EVERY '
        'widget at once', () async {
      final purchases = FakePurchasesService();
      final c = container(flags: _paywallOn, purchases: purchases);
      await started(c);
      expect(stored().isLocked, isTrue);
      final before = (
        store.refreshCount,
        store.focusRefreshCount,
        store.workSplitRefreshCount,
        store.pomodoroRefreshCount,
      );

      purchases.emit(const PlusCustomer(plusActive: true, inTrial: true));
      await settle();
      expect(stored().isLocked, isFalse);
      expect(store.refreshCount, before.$1 + 1);
      expect(store.focusRefreshCount, before.$2 + 1);
      expect(store.workSplitRefreshCount, before.$3 + 1);
      expect(store.pomodoroRefreshCount, before.$4 + 1);

      // The trial ends: locked again on the next refresh (no grandfathering).
      purchases.emit(PlusCustomer.free);
      await settle();
      expect(stored().isLocked, isTrue);
      expect(store.pomodoroRefreshCount, before.$4 + 2);
    });

    test('app start redraws every widget (incl. Pomodoro)', () async {
      final c = container(flags: _paywallOn, purchases: FakePurchasesService());
      await started(c);
      expect(store.pomodoroRefreshCount, greaterThan(0));
      expect(store.workSplitRefreshCount, greaterThan(0));
    });
  });
}
