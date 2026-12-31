import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_events.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/core/links/external_links.dart';
import 'package:habit_quest/core/theme/app_theme.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/ads/ad_service.dart';
import 'package:habit_quest/features/entitlements/entitlements.dart';
import 'package:habit_quest/features/plus/fake_purchases_service.dart';
import 'package:habit_quest/features/plus/plus_constants.dart';
import 'package:habit_quest/features/plus/plus_models.dart';
import 'package:habit_quest/features/plus/plus_status.dart';
import 'package:habit_quest/features/plus/purchases_service.dart';
import 'package:habit_quest/features/plus/ui/paywall_screen.dart';

import '../../helpers/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

class _Harness {
  final FakePurchasesService service;
  final FakeAnalytics analytics;
  final List<Uri> opened;
  final ProviderContainer container;

  _Harness(this.service, this.analytics, this.opened, this.container);
}

Future<_Harness> _pump(
  WidgetTester tester, {
  PurchasesService? service,
  PaywallSource source = PaywallSource.settings,
  ThemeData? theme,
  Size size = const Size(400, 1400),
  bool settle = true,
  String? lockedWidget,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = service is FakePurchasesService
      ? service
      : FakePurchasesService(offeringResult: samplePlusOffering);
  final analytics = FakeAnalytics();
  final opened = <Uri>[];
  final container = ProviderContainer(
    overrides: [
      ...signedInOverrides(),
      purchasesServiceProvider.overrideWithValue(service ?? fake),
      plusStatusCacheProvider.overrideWithValue(
        PlusStatusCache(MemoryStringStore()),
      ),
      featureFlagsProvider.overrideWithValue(
        const FeatureFlags(paywall: true),
      ),
      analyticsProvider.overrideWithValue(analytics),
      externalLinkOpenerProvider.overrideWithValue((uri) async {
        opened.add(uri);
        return true;
      }),
    ],
  );
  addTearDown(container.dispose);
  container.listen(plusControllerProvider, (_, _) {});
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        home: PaywallScreen(source: source, lockedWidget: lockedWidget),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return _Harness(fake, analytics, opened, container);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('loading, then both packages with the store prices', (
    tester,
  ) async {
    final gate = Completer<void>();
    final service = FakePurchasesService(offeringResult: samplePlusOffering)
      ..offeringGate = gate;
    await _pump(tester, service: service, settle: false);
    await tester.pump();
    expect(_key('paywall-loading'), findsOneWidget);
    expect(_key('paywall-buy'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(_key('paywall-loading'), findsNothing);
    expect(find.text(r'$29.99 / year'), findsOneWidget);
    expect(find.text(r'$2.99 / month'), findsOneWidget);
    // 29.99 vs 12 × 2.99 = 35.88 → 16% (computed, never hard-coded).
    expect(find.text('Save 16%'), findsOneWidget);
    // What Plus gives.
    expect(find.text('Unlimited projects'), findsOneWidget);
    expect(find.text('No ads'), findsOneWidget);
    expect(find.text('Every home-screen widget'), findsOneWidget);
    expect(find.text('The Pomodoro widget'), findsOneWidget);
    // Restore, Terms, Privacy and the auto-renewal wording.
    expect(_key('paywall-restore'), findsOneWidget);
    expect(_key('paywall-terms'), findsOneWidget);
    expect(_key('paywall-privacy'), findsOneWidget);
    final terms = tester.widget<Text>(_key('paywall-renewal-terms')).data!;
    expect(terms, contains(r'$29.99 per year'));
    expect(terms, contains('renews automatically'));
    expect(terms, contains('24 hours before'));
  });

  testWidgets('the 2-week trial line when the product has an intro offer', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text(r'2 weeks free, then $29.99 / year'), findsOneWidget);
    expect(find.text(r'2 weeks free, then $2.99 / month'), findsOneWidget);
    expect(find.text('Start 2 weeks free'), findsOneWidget);
    final terms = tester.widget<Text>(_key('paywall-renewal-terms')).data!;
    expect(terms, contains('2 weeks free trial converts'));
  });

  testWidgets('no intro offer (or not eligible): no trial line', (tester) async {
    final service = FakePurchasesService(
      offeringResult: const PlusOffering(
        monthly: PlusPackage(
          id: PlusIds.monthlyPackage,
          period: PlusPeriod.monthly,
          priceString: '2,99 €',
          price: 2.99,
          currencyCode: 'EUR',
        ),
        annual: PlusPackage(
          id: PlusIds.annualPackage,
          period: PlusPeriod.annual,
          priceString: '29,99 €',
          price: 29.99,
          currencyCode: 'EUR',
        ),
      ),
    );
    await _pump(tester, service: service);
    expect(find.textContaining('free, then'), findsNothing);
    expect(find.text('Subscribe'), findsOneWidget);
    // The store's own formatting is shown as is.
    expect(find.text('29,99 € / year'), findsOneWidget);
  });

  testWidgets('paywall_shown with its source', (tester) async {
    final h = await _pump(tester, source: PaywallSource.projectLimit);
    expect(h.analytics.log, contains('paywall_shown {source: project_limit}'));
  });

  testWidgets('a locked widget\'s tap: widget_locked_tap with its kind', (
    tester,
  ) async {
    final h = await _pump(
      tester,
      source: PaywallSource.link,
      lockedWidget: 'pomodoro',
    );
    expect(h.analytics.log, [
      'widget_locked_tap {widget: pomodoro}',
      'paywall_shown {source: link}',
    ]);
    final plain = await _pump(tester);
    expect(plain.analytics.names, isNot(contains('widget_locked_tap')));
  });

  testWidgets('purchase (yearly preselected): completed, Plus at once', (
    tester,
  ) async {
    final h = await _pump(tester);
    await _tap(tester, _key('paywall-buy'));
    expect(h.service.purchased, [PlusIds.annualPackage]);
    expect(h.analytics.log, contains('purchase_started {package: annual}'));
    expect(
      h.analytics.log,
      contains('purchase_completed {package: annual, trial: yes}'),
    );
    expect(_key('paywall-subscribed'), findsOneWidget);
    expect(find.text('Welcome to Perseveo Plus. Thank you!'), findsOneWidget);
    expect(h.container.read(entitlementsProvider), Entitlements.plus);
    expect(h.container.read(adsVisibleProvider), isFalse);
  });

  testWidgets('pick monthly, then buy; busy while the store sheet is open', (
    tester,
  ) async {
    final gate = Completer<void>();
    final service = FakePurchasesService(offeringResult: samplePlusOffering)
      ..purchaseGate = gate;
    final h = await _pump(tester, service: service);
    await _tap(tester, _key('paywall-package-monthly'));
    await tester.ensureVisible(_key('paywall-buy'));
    await tester.tap(_key('paywall-buy'));
    await tester.pump();
    expect(_key('paywall-busy'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(h.service.purchased, [PlusIds.monthlyPackage]);
    expect(h.analytics.log, contains('purchase_started {package: monthly}'));
  });

  testWidgets('cancel: back to the packages, no message', (tester) async {
    final service = FakePurchasesService(offeringResult: samplePlusOffering)
      ..nextPurchase = const PurchaseCancelled();
    final h = await _pump(tester, service: service);
    await _tap(tester, _key('paywall-buy'));
    expect(h.analytics.log, contains('purchase_cancelled {package: annual}'));
    expect(_key('paywall-message'), findsNothing);
    expect(_key('paywall-buy'), findsOneWidget);
    expect(h.container.read(entitlementsProvider), Entitlements.free);
  });

  testWidgets('error: a calm message and purchase_failed with the code', (
    tester,
  ) async {
    final service = FakePurchasesService(offeringResult: samplePlusOffering)
      ..nextPurchase = const PurchaseFailed('network_error');
    final h = await _pump(tester, service: service);
    await _tap(tester, _key('paywall-buy'));
    expect(
      h.analytics.log,
      contains('purchase_failed {package: annual, code: network_error}'),
    );
    expect(
      find.text('The purchase didn\'t go through. Please try again.'),
      findsOneWidget,
    );
    expect(_key('paywall-buy'), findsOneWidget);
  });

  testWidgets('the prices could not be loaded: retry', (tester) async {
    final service = FakePurchasesService(offeringResult: samplePlusOffering)
      ..offeringError = 'network_error';
    await _pump(tester, service: service);
    expect(_key('paywall-load-error'), findsOneWidget);
    service.offeringError = null;
    await _tap(tester, _key('paywall-retry'));
    expect(find.text(r'$29.99 / year'), findsOneWidget);
  });

  group('restore', () {
    testWidgets('found: Plus restored', (tester) async {
      final service = FakePurchasesService(offeringResult: samplePlusOffering)
        ..restoreResult = const PlusCustomer(plusActive: true);
      final h = await _pump(tester, service: service);
      await _tap(tester, _key('paywall-restore'));
      expect(h.service.restores, 1);
      expect(h.analytics.log, contains('restore_completed {plus: yes}'));
      expect(find.text('Perseveo Plus restored.'), findsOneWidget);
      expect(_key('paywall-subscribed'), findsOneWidget);
    });

    testWidgets('nothing to restore', (tester) async {
      final h = await _pump(tester);
      await _tap(tester, _key('paywall-restore'));
      expect(h.analytics.log, contains('restore_completed {plus: no}'));
      expect(find.textContaining('No Perseveo Plus subscription'), findsOne);
    });

    testWidgets('failed', (tester) async {
      final service = FakePurchasesService(offeringResult: samplePlusOffering)
        ..restoreError = 'network_error';
      final h = await _pump(tester, service: service);
      await _tap(tester, _key('paywall-restore'));
      expect(h.analytics.names, isNot(contains('restore_completed')));
      expect(find.textContaining('could not be restored'), findsOneWidget);
    });
  });

  testWidgets('no purchases in this build: "not available in this build"', (
    tester,
  ) async {
    await _pump(tester, service: const NoopPurchasesService());
    expect(_key('paywall-unavailable'), findsOneWidget);
    expect(find.text('Purchases are not available in this build.'), findsOne);
    expect(_key('paywall-buy'), findsNothing);
    expect(_key('paywall-restore'), findsNothing);
    // What Plus gives is still explained.
    expect(find.text('Unlimited projects'), findsOneWidget);
  });

  testWidgets('subscribed: plan, trial end and Manage subscription', (
    tester,
  ) async {
    final service = FakePurchasesService(
      offeringResult: samplePlusOffering,
      customer: PlusCustomer(
        plusActive: true,
        inTrial: true,
        expiresAt: DateTime(2027, 1, 9),
        managementUrl: 'https://apps.apple.com/account/subscriptions',
      ),
    );
    final h = await _pump(tester, service: service);
    expect(_key('paywall-subscribed'), findsOneWidget);
    expect(find.textContaining('Free trial until'), findsOneWidget);
    expect(_key('paywall-buy'), findsNothing);
    await _tap(tester, _key('paywall-manage'));
    expect(h.opened.single.toString(),
        'https://apps.apple.com/account/subscriptions');
  });

  testWidgets('Terms and Privacy open the website', (tester) async {
    final h = await _pump(tester);
    await _tap(tester, _key('paywall-terms'));
    await _tap(tester, _key('paywall-privacy'));
    expect(h.opened, [PerseveoLinks.terms, PerseveoLinks.privacyPolicy]);
  });

  testWidgets('dark theme on a small phone: no overflow', (tester) async {
    await _pump(tester, theme: AppTheme.dark, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      _key('paywall-privacy'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_key('paywall-privacy'), findsOneWidget);
  });

  test('paywallSourceFor maps the /plus?from= values', () {
    expect(paywallSourceFor('settings'), PaywallSource.settings);
    expect(paywallSourceFor('project_limit'), PaywallSource.projectLimit);
    expect(paywallSourceFor('week_three'), PaywallSource.weekThree);
    expect(paywallSourceFor(null), PaywallSource.link);
  });

  test('trial length text', () {
    expect(trialLengthText(14), '2 weeks');
    expect(trialLengthText(7), '1 week');
    expect(trialLengthText(3), '3 days');
  });

  test('yearly saving needs both packages in the same currency', () {
    expect(samplePlusOffering.annualSavingPercent, 16);
    const mixed = PlusOffering(
      monthly: PlusPackage(
        id: 'm',
        period: PlusPeriod.monthly,
        priceString: '',
        price: 2.99,
        currencyCode: 'USD',
      ),
      annual: PlusPackage(
        id: 'a',
        period: PlusPeriod.annual,
        priceString: '',
        price: 29.99,
        currencyCode: 'EUR',
      ),
    );
    expect(mixed.annualSavingPercent, isNull);
    expect(
      const PlusOffering(monthly: null, annual: null).annualSavingPercent,
      isNull,
    );
  });
}
