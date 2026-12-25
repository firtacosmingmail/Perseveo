import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/links/external_links.dart';

import '../../helpers/fake_ad_service.dart';
import '../../helpers/test_app.dart';

void main() {
  Finder key(String k) => find.byKey(ValueKey(k));

  void tallScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(420, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('reached from Settings › Privacy', (tester) async {
    tallScreen(tester);
    await pumpHabitQuestApp(
      tester,
      initialLocation: '/profile/settings',
      overrides: [fakeAdsOverride()],
    );
    await tester.scrollUntilVisible(key('settings-privacy'), 200);
    await tester.tap(key('settings-privacy'));
    await tester.pumpAndSettle();
    expect(key('privacy-screen'), findsOneWidget);
    expect(find.text('Your privacy'), findsWidgets);
  });

  group('Privacy screen', () {
    Future<List<Uri>> pump(
      WidgetTester tester, {
      FakeAdService? ads,
      bool analytics = false,
      bool opens = true,
    }) async {
      tallScreen(tester);
      final opened = <Uri>[];
      await pumpHabitQuestApp(
        tester,
        initialLocation: '/profile/settings/privacy',
        overrides: [
          fakeAdsOverride(ads),
          if (analytics) analyticsAvailableProvider.overrideWithValue(true),
          externalLinkOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return opens;
          }),
        ],
      );
      await tester.pumpAndSettle();
      return opened;
    }

    testWidgets('calendar, ads and analytics sections', (tester) async {
      await pump(tester);
      for (final k in [
        'privacy-calendar',
        'privacy-ads',
        'privacy-analytics',
        'privacy-more',
      ]) {
        expect(key(k), findsOneWidget, reason: k);
      }
      final calendar = tester.widget<Text>(key('privacy-calendar-text'));
      expect(calendar.data, contains('doesn’t access your calendar'));
      expect(find.textContaining('Not available yet'), findsOneWidget);
      expect(find.text('How to turn ad tracking off'), findsOneWidget);
      expect(find.textContaining('Privacy & Security › Tracking'), findsOne);
      expect(find.textContaining('Delete advertising ID'), findsOne);
      // No PostHog key in tests: no switch, a plain note instead.
      expect(key('settings-analytics'), findsNothing);
      expect(key('privacy-analytics-off'), findsOneWidget);
      // Without a UMP entry point, no consent button.
      expect(key('privacy-ad-choices'), findsNothing);
    });

    testWidgets('opens the policy and the deletion page', (tester) async {
      final opened = await pump(tester);
      await tester.tap(key('privacy-policy-link'));
      await tester.pumpAndSettle();
      await tester.tap(key('privacy-delete-account-link'));
      await tester.pumpAndSettle();
      expect(opened, [
        Uri.parse('https://perseveo.csmf.ro/privacy'),
        Uri.parse('https://perseveo.csmf.ro/delete-account'),
      ]);
    });

    testWidgets('says where to go when a link fails', (tester) async {
      await pump(tester, opens: false);
      await tester.tap(key('privacy-policy-link'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('perseveo.csmf.ro/privacy'),
        findsWidgets,
      );
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('reopens the UMP form when Google requires it', (
      tester,
    ) async {
      final ads = FakeAdService(privacyRequired: true);
      await pump(tester, ads: ads);
      await tester.tap(key('privacy-ad-choices'));
      await tester.pumpAndSettle();
      expect(ads.showPrivacyOptionsCalls, 1);
    });

    testWidgets('shows the analytics switch when analytics is built in', (
      tester,
    ) async {
      await pump(tester, analytics: true);
      expect(key('settings-analytics'), findsOneWidget);
      expect(key('privacy-analytics-off'), findsNothing);
    });
  });
}
