import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/router/app_router.dart';
import 'package:habit_quest/data/remote/api_exception.dart';
import 'package:habit_quest/data/remote/fake_account_api.dart';
import 'package:habit_quest/data/remote/fake_auth_api.dart';
import 'package:habit_quest/data/remote/fake_quotes_api.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/auth/auth_providers.dart';
import 'package:habit_quest/features/auth/session_store.dart';
import 'package:habit_quest/features/habits/habit_form_screen.dart';
import 'package:habit_quest/features/quotes/quotes_providers.dart';
import 'package:habit_quest/features/today/today_screen.dart';

import '../../helpers/fake_ad_service.dart';
import '../../helpers/test_app.dart';

/// Sunday 2026-10-18, noon: q3 is today's quote.
DateTime clock() => DateTime(2026, 10, 18, 12);

const _todayText = 'Little by little, one travels far.';

Finder _key(String k) => find.byKey(ValueKey(k));

void main() {
  late FakeQuotesApi api;
  late QuotesCache cache;

  setUp(() {
    api = FakeQuotesApi(now: clock);
    cache = QuotesCache(MemoryStringStore());
  });

  Future<ProviderContainer> pumpToday(
    WidgetTester tester, {
    bool signedIn = true,
    List<Override> overrides = const [],
  }) {
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return pumpHabitQuestApp(
      tester,
      clock: clock,
      initialLocation: '/today',
      signedIn: signedIn,
      quotesApi: api,
      overrides: [
        quotesCacheProvider.overrideWithValue(cache),
        accountApiProvider.overrideWithValue(FakeAccountApi()),
        fakeAdsOverride(),
        ...overrides,
      ],
    );
  }

  /// Today is shown in full, with no error text or snackbar.
  void expectCalmToday() {
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.text('Next block'), findsOneWidget);
    expect(find.text('Habits'), findsOneWidget);
    expect(find.textContaining('went wrong'), findsNothing);
    expect(find.textContaining('ApiException'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  }

  group('quote of the day on Today', () {
    testWidgets('shows today\'s quote above the next block', (tester) async {
      await pumpToday(tester);
      expect(_key('today-quote-card'), findsOneWidget);
      expect(find.text('Quote of the day'), findsOneWidget);
      expect(find.text('“$_todayText”'), findsOneWidget);
      expect(
        tester.getTopLeft(_key('today-quote-card')).dy,
        lessThan(tester.getTopLeft(find.text('Next block')).dy),
      );
      expectCalmToday();
    });

    testWidgets('offline without a cached quote: no card, no gap, no error', (
      tester,
    ) async {
      api.offline = true;
      await pumpToday(tester);
      expect(_key('today-quote-card'), findsNothing);
      expect(find.text('Quote of the day'), findsNothing);
      expectCalmToday();
    });

    testWidgets('offline with a cached quote: the cached quote shows', (
      tester,
    ) async {
      // Cached on an earlier, online open (signed in as test-user).
      await tester.runAsync(() async {
        await cache.claim(testSession.user.id);
        await cache.saveDailyQuote(
          await FakeQuotesApi(now: clock).quoteOfDay(DateTime(2026, 10, 18)),
        );
      });
      api.offline = true;
      await pumpToday(tester);
      expect(_key('today-quote-card'), findsOneWidget);
      expect(find.text('“$_todayText”'), findsOneWidget);
      expectCalmToday();
    });

    testWidgets('the quotes function failing: no card, no error', (
      tester,
    ) async {
      api.failNextWith = const ApiException(
        status: 500,
        code: ApiException.internalError,
        message: 'boom',
      );
      await pumpToday(tester);
      expect(_key('today-quote-card'), findsNothing);
      expectCalmToday();
    });

    testWidgets('right after the first login, the quote is on Today', (
      tester,
    ) async {
      final auth = FakeAuthApi()..addUser('new@example.com', 'secret1');
      final c = await pumpToday(
        tester,
        signedIn: false,
        overrides: [
          authApiProvider.overrideWithValue(auth),
          sessionStoreProvider.overrideWithValue(InMemorySessionStore()),
          authControllerProvider.overrideWith(
            () => AuthController(proactiveRefresh: false),
          ),
          backendConfigOverride,
        ],
      );
      await tester.enterText(_key('auth-email'), 'new@example.com');
      await tester.enterText(_key('auth-password'), 'secret1');
      await tester.ensureVisible(_key('auth-submit'));
      await tester.tap(_key('auth-submit'));
      await tester.pumpAndSettle();
      expect(
        c.read(routerProvider).routerDelegate.currentConfiguration.uri.path,
        '/today',
      );
      expect(_key('today-quote-card'), findsOneWidget);
      expect(find.text('“$_todayText”'), findsOneWidget);
    });
  });

  group('Habits "+" on Today', () {
    for (final brightness in Brightness.values) {
      testWidgets('next to the Habits title, labelled, opens the form '
          '(${brightness.name})', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await pumpToday(tester);
        expect(
          Theme.of(tester.element(find.byType(TodayScreen))).brightness,
          brightness,
        );

        final plus = _key('today-new-habit');
        expect(plus, findsOneWidget);
        expect(find.widgetWithText(TextButton, 'New habit'), findsNothing);
        // Right next to the title, on the same line.
        final title = tester.getRect(find.text('Habits'));
        final button = tester.getRect(plus);
        expect(button.left - title.right, lessThan(24));
        expect((button.center.dy - title.center.dy).abs(), lessThan(4));
        // Accessible label and a full-size tap target.
        final semantics = tester.ensureSemantics();
        expect(
          tester.getSemantics(plus),
          matchesSemantics(
            label: 'New habit',
            isButton: true,
            hasTapAction: true,
            hasFocusAction: true,
            hasEnabledState: true,
            isEnabled: true,
            isFocusable: true,
          ),
        );
        semantics.dispose();
        expect(button.width, greaterThanOrEqualTo(48));
        expect(button.height, greaterThanOrEqualTo(48));

        await tester.tap(plus);
        await tester.pumpAndSettle();
        final form = tester.widget<HabitFormScreen>(
          find.byType(HabitFormScreen),
        );
        expect(form.habitId, isNull);
      });
    }
  });
}
