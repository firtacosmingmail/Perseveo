import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_events.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/ads/ad_service.dart';
import 'package:habit_quest/features/analytics/analytics_bootstrap.dart';
import 'package:habit_quest/features/analytics/analytics_consent.dart';
import 'package:habit_quest/features/analytics/analytics_consent_ui.dart';

import '../../helpers/fake_ad_service.dart';
import '../../helpers/test_app.dart';

void main() {
  group('consent rules', () {
    late FakeAnalytics analytics;
    late MemoryStringStore storage;

    ProviderContainer make() {
      final c = ProviderContainer(
        overrides: [
          analyticsAvailableProvider.overrideWithValue(true),
          analyticsProvider.overrideWithValue(analytics),
          analyticsConsentStoreProvider.overrideWithValue(
            AnalyticsConsentStore(storage),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() {
      analytics = FakeAnalytics(enabled: false);
      storage = MemoryStringStore();
    });

    test('EEA/UK: off until the user says yes', () async {
      final c = make();
      final consent = c.read(analyticsConsentProvider.notifier)..start();
      consent.setRegion(ConsentRegion.required);
      expect(c.read(analyticsConsentProvider).needsPrompt, isTrue);
      analytics.planExported();
      expect(analytics.enabled, isFalse);
      expect(analytics.events, isEmpty);

      await consent.setAllowed(true);
      expect(analytics.enabled, isTrue);
      expect(c.read(analyticsConsentProvider).needsPrompt, isFalse);
      analytics.planExported();
      expect(analytics.names, ['plan_exported']);
    });

    test('EEA/UK: "no" keeps it off', () async {
      final c = make();
      final consent = c.read(analyticsConsentProvider.notifier)
        ..setRegion(ConsentRegion.required);
      await consent.setAllowed(false);
      expect(analytics.enabled, isFalse);
      expect(c.read(analyticsConsentProvider).needsPrompt, isFalse);
    });

    test('nothing is sent while UMP is still pending', () {
      final c = make();
      c.read(analyticsConsentProvider.notifier).start();
      expect(c.read(analyticsConsentProvider).region, ConsentRegion.pending);
      expect(analytics.enabled, isFalse);
    });

    test('elsewhere: on by default, no prompt', () {
      final c = make();
      c.read(analyticsConsentProvider.notifier).setRegion(
        ConsentRegion.notRequired,
      );
      expect(analytics.enabled, isTrue);
      expect(c.read(analyticsConsentProvider).needsPrompt, isFalse);
    });

    test('unknown region (no UMP: web, ads off): asks like the EEA', () {
      final c = make();
      c.read(analyticsConsentProvider.notifier).setRegion(
        ConsentRegion.unknown,
      );
      expect(analytics.enabled, isFalse);
      expect(c.read(analyticsConsentProvider).needsPrompt, isTrue);
    });

    test('an opt-out is remembered and wins over the default', () async {
      final first = make();
      await first.read(analyticsConsentProvider.notifier).setAllowed(false);

      analytics = FakeAnalytics(enabled: false);
      final next = make();
      next.read(analyticsConsentProvider.notifier)
        ..start()
        ..setRegion(ConsentRegion.notRequired);
      expect(next.read(analyticsConsentProvider).choice, AnalyticsChoice.denied);
      expect(analytics.enabled, isFalse);
      analytics
        ..identify('u1')
        ..planExported();
      expect(analytics.events, isEmpty);
      expect(analytics.identified, isEmpty);
    });

    test('a previous yes applies at launch, before UMP finishes', () async {
      await AnalyticsConsentStore(storage).setChoice(AnalyticsChoice.granted);
      final c = make();
      c.read(analyticsConsentProvider.notifier).start();
      expect(analytics.enabled, isTrue);
    });

    test('a build without a key never enables anything', () {
      final c = ProviderContainer(
        overrides: [analyticsProvider.overrideWithValue(analytics)],
      );
      addTearDown(c.dispose);
      c.read(analyticsConsentProvider.notifier).setRegion(
        ConsentRegion.notRequired,
      );
      expect(analytics.enabled, isFalse);
    });
  });

  group('bootstrap (after the UMP form)', () {
    Widget app({
      required FakeAnalytics analytics,
      required FakeAdService ads,
      required MemoryStringStore storage,
    }) => wrapForTest(
      const AnalyticsBootstrap(child: Text('home')),
      overrides: [
        analyticsAvailableProvider.overrideWithValue(true),
        analyticsProvider.overrideWithValue(analytics),
        analyticsConsentStoreProvider.overrideWithValue(
          AnalyticsConsentStore(storage),
        ),
        adServiceProvider.overrideWithValue(ads),
        adsVisibleProvider.overrideWithValue(true),
      ],
    );

    testWidgets('EEA/UK: shows the prompt once; Allow turns it on', (
      tester,
    ) async {
      final analytics = FakeAnalytics(enabled: false);
      final storage = MemoryStringStore();
      final ads = FakeAdService(managesConsent: true, umpConsentRequired: true);
      await tester.pumpWidget(
        app(analytics: analytics, ads: ads, storage: storage),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('analytics-consent-dialog')), findsOne);
      expect(analytics.enabled, isFalse);
      await tester.tap(find.byKey(const ValueKey('analytics-consent-allow')));
      await tester.pumpAndSettle();
      expect(analytics.enabled, isTrue);
      expect(
        AnalyticsConsentStore(storage).choice,
        AnalyticsChoice.granted,
      );

      // Next launch: answered, no prompt.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        app(analytics: FakeAnalytics(enabled: false), ads: ads, storage: storage),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('analytics-consent-dialog')), findsNothing);
    });

    testWidgets('EEA/UK: No thanks keeps it off', (tester) async {
      final analytics = FakeAnalytics(enabled: false);
      final storage = MemoryStringStore();
      await tester.pumpWidget(
        app(
          analytics: analytics,
          ads: FakeAdService(managesConsent: true, umpConsentRequired: true),
          storage: storage,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('analytics-consent-deny')));
      await tester.pumpAndSettle();
      expect(analytics.enabled, isFalse);
      expect(AnalyticsConsentStore(storage).choice, AnalyticsChoice.denied);
    });

    testWidgets('outside the EEA/UK: on, no prompt', (tester) async {
      final analytics = FakeAnalytics(enabled: false);
      await tester.pumpWidget(
        app(
          analytics: analytics,
          ads: FakeAdService(managesConsent: true, umpConsentRequired: false),
          storage: MemoryStringStore(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('analytics-consent-dialog')), findsNothing);
      expect(analytics.enabled, isTrue);
    });
  });

  group('Settings switch', () {
    testWidgets('turning it off opts out: no more events', (tester) async {
      final analytics = FakeAnalytics(enabled: false);
      final storage = MemoryStringStore();
      late WidgetRef widgetRef;
      await tester.pumpWidget(
        wrapForTest(
          Consumer(
            builder: (context, ref, _) {
              widgetRef = ref;
              return const SingleChildScrollView(
                child: Card(child: AnalyticsSwitchTile()),
              );
            },
          ),
          overrides: [
            analyticsAvailableProvider.overrideWithValue(true),
            analyticsProvider.overrideWithValue(analytics),
            analyticsConsentStoreProvider.overrideWithValue(
              AnalyticsConsentStore(storage),
            ),
          ],
        ),
      );
      widgetRef
          .read(analyticsConsentProvider.notifier)
          .setRegion(ConsentRegion.notRequired);
      await tester.pump();
      expect(find.text('Share anonymous usage analytics'), findsOne);
      final tile = find.byKey(const ValueKey('settings-analytics'));
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      expect(analytics.enabled, isFalse);
      expect(AnalyticsConsentStore(storage).choice, AnalyticsChoice.denied);
      analytics.planExported();
      expect(analytics.events, isEmpty);

      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(analytics.enabled, isTrue);
    });

    testWidgets('hidden in builds without a PostHog key', (tester) async {
      await tester.pumpWidget(
        wrapForTest(const AnalyticsSwitchTile()),
      );
      expect(find.byKey(const ValueKey('settings-analytics')), findsNothing);
    });
  });
}
