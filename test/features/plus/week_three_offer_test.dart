import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/entitlements/entitlements.dart';
import 'package:habit_quest/features/plus/fake_purchases_service.dart';
import 'package:habit_quest/features/plus/plus_models.dart';
import 'package:habit_quest/features/plus/plus_status.dart';
import 'package:habit_quest/features/plus/purchases_service.dart';
import 'package:habit_quest/features/plus/ui/paywall_screen.dart';
import 'package:habit_quest/features/plus/week_three_offer.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/models/projects_data.dart';
import 'package:habit_quest/features/projects/models/session_mark.dart';

import '../../helpers/test_app.dart';
import '../projects/helpers.dart';

Finder _key(String k) => find.byKey(ValueKey(k));

SessionMark _kept(DateTime day, {bool attended = true}) => SessionMark(
  timeBlockId: 'b1',
  date: day,
  attended: attended,
  updatedAt: DateTime.utc(2026, 1, 1),
);

final _block = weekly('b1', days: const {1, 2, 3, 4, 5});

ProjectsData _data(List<SessionMark> marks) => ProjectsData.fromRecords(
  projects: [project('p1')],
  timeBlocks: [_block],
  sessionMarks: marks,
);

/// Mon 2 Nov, Wed 11 Nov, Fri 20 Nov 2026: three different weeks.
final _threeWeeks = [
  _kept(DateTime(2026, 11, 2)),
  _kept(DateTime(2026, 11, 11)),
  _kept(DateTime(2026, 11, 20)),
];

void main() {
  group('keptBlockWeeks (fake clock)', () {
    test('counts different Monday-to-Sunday weeks with a kept block', () {
      expect(keptBlockWeeks(_data(_threeWeeks), DateTime(2026, 11, 23)), 3);
    });

    test('several kept blocks in one week count once', () {
      final marks = [
        _kept(DateTime(2026, 11, 2)),
        _kept(DateTime(2026, 11, 4)),
        _kept(DateTime(2026, 11, 8)), // Sunday, same week
      ];
      expect(keptBlockWeeks(_data(marks), DateTime(2026, 11, 23)), 1);
    });

    test('ignores marks after today and marks that are not attended', () {
      final marks = [
        ..._threeWeeks,
        _kept(DateTime(2026, 11, 30)),
        _kept(DateTime(2026, 11, 25), attended: false),
      ];
      expect(keptBlockWeeks(_data(marks), DateTime(2026, 11, 19)), 2);
      expect(keptBlockWeeks(_data(marks), DateTime(2026, 11, 20)), 3);
    });

    test('mondayOf', () {
      expect(mondayOf(DateTime(2026, 11, 8)), DateTime(2026, 11, 2));
      expect(mondayOf(DateTime(2026, 11, 9)), DateTime(2026, 11, 9));
      // Across a month boundary.
      expect(mondayOf(DateTime(2026, 12, 3)), DateTime(2026, 11, 30));
    });
  });

  group('weekThreeOfferDue', () {
    test('free, offered, not shown, three weeks: due', () {
      expect(
        weekThreeOfferDue(
          plusOffered: true,
          plan: Plan.free,
          alreadyShown: false,
          keptWeeks: 3,
        ),
        isTrue,
      );
    });

    test('not before three weeks, never twice, never for Plus or when Plus '
        'is not for sale', () {
      bool due({
        bool offered = true,
        Plan plan = Plan.free,
        bool shown = false,
        int weeks = 3,
      }) => weekThreeOfferDue(
        plusOffered: offered,
        plan: plan,
        alreadyShown: shown,
        keptWeeks: weeks,
      );
      expect(due(weeks: 2), isFalse);
      expect(due(shown: true), isFalse);
      expect(due(plan: Plan.plus), isFalse);
      expect(due(offered: false), isFalse);
    });
  });

  group('on the Today tab', () {
    Future<ProviderContainer> pump(
      WidgetTester tester, {
      required DateTime now,
      PlusCustomer customer = PlusCustomer.free,
      WeekThreeOfferStore? store,
      List<SessionMark>? marks,
    }) async {
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = await pumpHabitQuestApp(
        tester,
        clock: () => now,
        initialLocation: '/today',
        projectRepository: InMemoryProjectRepository(
          seed: ProjectRecords(
            projects: [project('p1')],
            timeBlocks: [_block],
            sessionMarks: marks ?? _threeWeeks,
          ),
        ),
        overrides: [
          featureFlagsProvider.overrideWithValue(
            const FeatureFlags(paywall: true),
          ),
          purchasesServiceProvider.overrideWithValue(
            FakePurchasesService(
              customer: customer,
              offeringResult: samplePlusOffering,
            ),
          ),
          plusStatusCacheProvider.overrideWithValue(
            PlusStatusCache(MemoryStringStore()),
          ),
          weekThreeOfferStoreProvider.overrideWithValue(
            store ?? WeekThreeOfferStore(MemoryStringStore()),
          ),
          analyticsProvider.overrideWithValue(FakeAnalytics()),
          badDayQuietOverride(),
        ],
      );
      c.listen(plusControllerProvider, (_, _) {});
      await tester.pumpAndSettle();
      return c;
    }

    testWidgets('after three weeks of kept blocks: shown once, then never', (
      tester,
    ) async {
      final store = WeekThreeOfferStore(MemoryStringStore());
      final now = DateTime(2026, 11, 23, 9);
      await pump(tester, now: now, store: store);
      expect(_key('week-three-offer'), findsOneWidget);
      expect(store.wasShown('test-user'), isTrue);

      await tester.tap(_key('week-three-see-plus'));
      await tester.pumpAndSettle();
      expect(find.byType(PaywallScreen), findsOneWidget);

      // A new app start with the same store: not again.
      await tester.pumpWidget(const SizedBox());
      await pump(tester, now: now, store: store);
      expect(_key('week-three-offer'), findsNothing);
    });

    testWidgets('"Not now" closes it for good', (tester) async {
      final store = WeekThreeOfferStore(MemoryStringStore());
      await pump(tester, now: DateTime(2026, 11, 23, 9), store: store);
      await tester.tap(_key('week-three-not-now'));
      await tester.pumpAndSettle();
      expect(_key('week-three-offer'), findsNothing);
      expect(find.byType(PaywallScreen), findsNothing);
      expect(store.wasShown('test-user'), isTrue);
    });

    testWidgets('two weeks only (fake clock before the third): not shown', (
      tester,
    ) async {
      await pump(tester, now: DateTime(2026, 11, 19, 9));
      expect(_key('week-three-offer'), findsNothing);
    });

    testWidgets('Plus (trial included): never shown', (tester) async {
      await pump(
        tester,
        now: DateTime(2026, 11, 23, 9),
        customer: const PlusCustomer(plusActive: true, inTrial: true),
      );
      expect(_key('week-three-offer'), findsNothing);
    });
  });
}
