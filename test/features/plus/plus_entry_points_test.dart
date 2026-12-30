import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/core/links/external_links.dart';
import 'package:habit_quest/core/router/app_routes.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/plus/fake_purchases_service.dart';
import 'package:habit_quest/features/plus/plus_models.dart';
import 'package:habit_quest/features/plus/plus_status.dart';
import 'package:habit_quest/features/plus/purchases_service.dart';
import 'package:habit_quest/features/plus/ui/paywall_screen.dart';
import 'package:habit_quest/features/widgets_bridge/widget_links.dart';

import '../../helpers/test_app.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  test('perseveo://plus maps to /plus (for the widget task)', () {
    expect(
      widgetDeepLinkLocation(Uri.parse('perseveo://plus')),
      '/plus?from=link',
    );
    expect(AppRoutes.plusFrom(AppRoutes.plusFromSettings), '/plus?from=settings');
  });

  Future<(FakeAnalytics, List<Uri>)> pumpAt(
    WidgetTester tester,
    String location, {
    PlusCustomer customer = PlusCustomer.free,
    FeatureFlags flags = const FeatureFlags(paywall: true),
  }) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final analytics = FakeAnalytics();
    final opened = <Uri>[];
    final c = await pumpHabitQuestApp(
      tester,
      initialLocation: location,
      overrides: [
        featureFlagsProvider.overrideWithValue(flags),
        purchasesServiceProvider.overrideWithValue(
          FakePurchasesService(
            customer: customer,
            offeringResult: samplePlusOffering,
          ),
        ),
        plusStatusCacheProvider.overrideWithValue(
          PlusStatusCache(MemoryStringStore()),
        ),
        analyticsProvider.overrideWithValue(analytics),
        externalLinkOpenerProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
        badDayQuietOverride(),
      ],
    );
    c.listen(plusControllerProvider, (_, _) {});
    await tester.pumpAndSettle();
    return (analytics, opened);
  }

  testWidgets('the /plus route opens the paywall, source from the link', (
    tester,
  ) async {
    final (analytics, _) = await pumpAt(tester, '/plus?from=link');
    expect(find.byType(PaywallScreen), findsOneWidget);
    expect(analytics.log, contains('paywall_shown {source: link}'));
    // No ads on it (the fake ad service is not even installed; the screen
    // has no AdSlot).
    expect(find.byKey(const ValueKey('fake-ad-habitsList')), findsNothing);
  });

  testWidgets('Settings › Perseveo Plus opens the paywall', (tester) async {
    final (analytics, _) = await pumpAt(tester, AppRoutes.settings);
    expect(_key('settings-plus'), findsOneWidget);
    expect(_key('settings-plus-manage'), findsNothing);
    await tester.tap(_key('settings-plus'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallScreen), findsOneWidget);
    expect(analytics.log, contains('paywall_shown {source: settings}'));
  });

  testWidgets('Settings when subscribed: Manage subscription opens the store '
      'page', (tester) async {
    final (_, opened) = await pumpAt(
      tester,
      AppRoutes.settings,
      customer: const PlusCustomer(plusActive: true),
    );
    expect(find.text('Active. Thank you!'), findsOneWidget);
    await tester.tap(_key('settings-plus-manage'));
    await tester.pumpAndSettle();
    expect(opened, hasLength(1));
    expect(opened.single.host, anyOf('play.google.com', 'apps.apple.com'));
  });

  testWidgets('Your privacy explains RevenueCat when purchases exist', (
    tester,
  ) async {
    await pumpAt(tester, AppRoutes.privacy);
    expect(_key('privacy-purchases-text'), findsOneWidget);
  });

  testWidgets('Settings with the paywall flag off: no Plus entry', (
    tester,
  ) async {
    await pumpAt(tester, AppRoutes.settings, flags: FeatureFlags.off);
    expect(_key('settings-plus'), findsNothing);
  });
}
