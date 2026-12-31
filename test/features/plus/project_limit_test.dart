import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/analytics/analytics_providers.dart';
import 'package:habit_quest/core/analytics/fake_analytics.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/features/plus/fake_purchases_service.dart';
import 'package:habit_quest/features/plus/plus_models.dart';
import 'package:habit_quest/features/plus/plus_status.dart';
import 'package:habit_quest/features/plus/purchases_service.dart';
import 'package:habit_quest/features/plus/ui/paywall_screen.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/domain/project_service.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';
import 'package:habit_quest/features/projects/ui/projects_screen.dart';

import '../../helpers/test_app.dart';
import '../projects/helpers.dart';

DateTime _clock() => DateTime(2026, 11, 18, 9);

Finder _key(String k) => find.byKey(ValueKey(k));

/// Paywall on, the guided setup off (plain "New project" name dialog).
const _flags = FeatureFlags(paywall: true);

Future<ProjectService> _pump(
  WidgetTester tester,
  InMemoryProjectRepository repo, {
  PlusCustomer customer = PlusCustomer.free,
  FeatureFlags flags = _flags,
  bool purchases = true,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = await pumpHabitQuestApp(
    tester,
    projectRepository: repo,
    clock: _clock,
    initialLocation: '/projects',
    overrides: [
      featureFlagsProvider.overrideWithValue(flags),
      purchasesServiceProvider.overrideWithValue(
        FakePurchasesService(
          available: purchases,
          customer: customer,
          offeringResult: samplePlusOffering,
        ),
      ),
      analyticsProvider.overrideWithValue(FakeAnalytics()),
      badDayQuietOverride(),
    ],
  );
  // Start the Plus state as PlusBootstrap does in the app.
  container.listen(plusControllerProvider, (_, _) {});
  await tester.pumpAndSettle();
  return container.read(projectServiceProvider);
}

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

InMemoryProjectRepository _repo(List<({String id, bool archived})> ps) =>
    InMemoryProjectRepository(
      seed: ProjectRecords(
        projects: [
          for (final p in ps)
            project(p.id, name: 'Project ${p.id}', archived: p.archived),
        ],
      ),
    );

void main() {
  testWidgets('free with no project: may create the first one', (tester) async {
    final service = await _pump(tester, _repo(const []));
    await tester.tap(_key('empty-create-project'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsNothing);
    await tester.enterText(_key('text-dialog-field'), 'First');
    await tester.tap(_key('text-dialog-ok'));
    await tester.pumpAndSettle();
    expect(service.data.projects.where((p) => !p.archived), hasLength(1));
  });

  testWidgets('free with one active project: New project shows the Plus '
      'offer instead, and it leads to /plus', (tester) async {
    final service = await _pump(
      tester,
      _repo(const [(id: 'p1', archived: false)]),
    );
    await tester.tap(_key('new-project-fab'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsOneWidget);
    expect(_key('text-dialog-field'), findsNothing);

    await tester.tap(_key('plus-limit-see-plus'));
    await tester.pumpAndSettle();
    expect(find.byType(PaywallScreen), findsOneWidget);
    expect(service.data.projects, hasLength(1));
  });

  testWidgets('"Not now" closes the offer and creates nothing', (tester) async {
    final service = await _pump(
      tester,
      _repo(const [(id: 'p1', archived: false)]),
    );
    await tester.tap(_key('new-project-fab'));
    await tester.pumpAndSettle();
    await tester.tap(_key('plus-limit-not-now'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsNothing);
    expect(find.byType(PaywallScreen), findsNothing);
    expect(service.data.projects, hasLength(1));
  });

  testWidgets('free with one active project: unarchiving another is blocked '
      '(menu and banner)', (tester) async {
    final service = await _pump(
      tester,
      _repo(const [(id: 'p1', archived: false), (id: 'p2', archived: true)]),
    );
    await _tapVisible(tester, _key('project-menu-p2'));
    await tester.tap(_key('project-unarchive'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsOneWidget);
    await tester.tap(_key('plus-limit-not-now'));
    await tester.pumpAndSettle();
    expect(service.data.project('p2')!.archived, isTrue);

    // The archived banner on the project screen.
    await _tapVisible(tester, _key('project-card-p2'));
    await _tapVisible(tester, _key('archived-banner-unarchive'));
    expect(_key('plus-limit-sheet'), findsOneWidget);
    await tester.tap(_key('plus-limit-not-now'));
    await tester.pumpAndSettle();
    expect(service.data.project('p2')!.archived, isTrue);
  });

  testWidgets('free with no active project: unarchiving one is allowed', (
    tester,
  ) async {
    final service = await _pump(
      tester,
      _repo(const [(id: 'p2', archived: true)]),
    );
    await _tapVisible(tester, _key('project-menu-p2'));
    await tester.tap(_key('project-unarchive'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsNothing);
    expect(service.data.project('p2')!.archived, isFalse);
  });

  testWidgets('an existing free user with several active projects keeps them '
      'all, viewable and editable, but cannot add more', (tester) async {
    final service = await _pump(
      tester,
      _repo(const [
        (id: 'p1', archived: false),
        (id: 'p2', archived: false),
        (id: 'p3', archived: false),
      ]),
    );
    // All three are listed: nothing hidden or deleted.
    for (final id in ['p1', 'p2', 'p3']) {
      expect(_key('project-card-$id'), findsOneWidget);
    }
    // Still editable: rename p3.
    await _tapVisible(tester, _key('project-menu-p3'));
    await tester.tap(_key('project-rename'));
    await tester.pumpAndSettle();
    await tester.enterText(_key('text-dialog-field'), 'Renamed');
    await tester.tap(_key('text-dialog-ok'));
    await tester.pumpAndSettle();
    expect(service.data.project('p3')!.name, 'Renamed');
    // Opening one works.
    await _tapVisible(tester, _key('project-card-p2'));
    expect(find.byType(ProjectsScreen), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // But no fourth one.
    await tester.tap(_key('new-project-fab'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsOneWidget);
    await tester.tap(_key('plus-limit-not-now'));
    await tester.pumpAndSettle();
    expect(service.data.projects, hasLength(3));
    // Archiving still works (and nothing is deleted).
    await _tapVisible(tester, _key('project-menu-p3'));
    await tester.tap(_key('project-archive'));
    await tester.pumpAndSettle();
    expect(service.data.project('p3')!.archived, isTrue);
    expect(service.data.projects, hasLength(3));
  });

  testWidgets('Plus: no limit', (tester) async {
    final service = await _pump(
      tester,
      _repo(const [(id: 'p1', archived: false), (id: 'p2', archived: true)]),
      customer: const PlusCustomer(plusActive: true),
    );
    await _tapVisible(tester, _key('project-menu-p2'));
    await tester.tap(_key('project-unarchive'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsNothing);
    expect(service.data.project('p2')!.archived, isFalse);

    await tester.tap(_key('new-project-fab'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsNothing);
    expect(_key('text-dialog-field'), findsOneWidget);
  });

  testWidgets('paywall flag off, or no purchases in this build: no limit', (
    tester,
  ) async {
    await _pump(
      tester,
      _repo(const [(id: 'p1', archived: false)]),
      flags: FeatureFlags.off,
    );
    await tester.tap(_key('new-project-fab'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsNothing);
    expect(_key('text-dialog-field'), findsOneWidget);
  });

  testWidgets('no purchases in this build (web, no key): no limit', (
    tester,
  ) async {
    await _pump(
      tester,
      _repo(const [(id: 'p1', archived: false)]),
      purchases: false,
    );
    await tester.tap(_key('new-project-fab'));
    await tester.pumpAndSettle();
    expect(_key('plus-limit-sheet'), findsNothing);
    expect(_key('text-dialog-field'), findsOneWidget);
  });
}
