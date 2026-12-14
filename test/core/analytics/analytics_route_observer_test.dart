import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/analytics_route_observer.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/router/app_router.dart';
import 'package:habit_quest/core/router/app_routes.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('sends a screen view per route template, never an id', (
    tester,
  ) async {
    final analytics = FakeAnalytics();
    final container = await pumpHabitQuestApp(
      tester,
      initialLocation: AppRoutes.today,
      overrides: [
        flagsOffOverride,
        analyticsProvider.overrideWithValue(analytics),
      ],
    );
    final router = container.read(routerProvider);

    router.go(AppRoutes.week);
    await tester.pumpAndSettle();
    router.go(AppRoutes.weekOf('2026-01-05'));
    await tester.pumpAndSettle();
    router.go(AppRoutes.projects);
    await tester.pumpAndSettle();
    router.go(AppRoutes.projectDetails('p-secret-123'));
    await tester.pumpAndSettle();
    router.go(AppRoutes.goalEditor('p-secret-123', 'g-secret-9'));
    await tester.pumpAndSettle();
    router.go(AppRoutes.habits);
    await tester.pumpAndSettle();
    router.push(AppRoutes.habitDetails('h-secret-1'));
    await tester.pumpAndSettle();
    router.go(AppRoutes.profile);
    await tester.pumpAndSettle();
    router.push(AppRoutes.settings);
    await tester.pumpAndSettle();

    expect(analytics.screens, [
      'today',
      'week', // the query change on the same screen is not sent again
      'projects',
      'project',
      'goal',
      'habits',
      'habit',
      'profile',
      'settings',
    ]);
    for (final s in analytics.screens) {
      expect(s, isNot(contains('secret')));
    }
  });

  test('screen names cover the main routes; unknown routes send nothing', () {
    expect(analyticsScreenNames['/today'], 'today');
    expect(analyticsScreenNames['/week'], 'week');
    expect(analyticsScreenNames['/projects'], 'projects');
    expect(analyticsScreenNames['/projects/:id'], 'project');
    expect(analyticsScreenNames['/projects/:id/goals/:gid'], 'goal');
    expect(analyticsScreenNames['/focus'], 'focus');
    expect(analyticsScreenNames['/profile/settings'], 'settings');
    expect(analyticsScreenNames['/profile'], 'profile');
    expect(analyticsScreenNames['/welcome'], 'welcome');
    expect(analyticsScreenNames['/splash'], isNull);
    for (final name in analyticsScreenNames.values) {
      expect(name, matches(RegExp(r'^[a-z_]+$')));
    }
  });
}
