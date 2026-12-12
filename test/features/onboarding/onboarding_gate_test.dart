import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/app.dart';
import 'package:habit_quest/core/config/feature_flags.dart';
import 'package:habit_quest/core/router/app_router.dart';
import 'package:habit_quest/data/remote/fake_quotes_api.dart';
import 'package:habit_quest/data/repositories/in_memory_habit_repository.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/domain/providers.dart';
import 'package:habit_quest/features/onboarding/data/onboarding_store.dart';
import 'package:habit_quest/features/onboarding/onboarding_providers.dart';
import 'package:habit_quest/features/onboarding/ui/onboarding_gate.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/models/clock_time.dart';
import 'package:habit_quest/features/projects/models/project.dart';
import 'package:habit_quest/features/projects/models/time_block.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';
import 'package:habit_quest/features/quotes/quotes_providers.dart';
import 'package:habit_quest/features/sync/sync_providers.dart';

import '../../helpers/test_app.dart';

final _now = DateTime(2026, 12, 1, 7);

/// A started sync whose status the test drives (the first pull of a
/// fresh sign-in on this device: never synced yet).
class _FakeSync extends SyncController {
  @override
  SyncStatus build() => const SyncStatus(phase: SyncPhase.signedOut);

  @override
  bool get isStarted => true;

  void emit(SyncStatus next) => state = next;
}

void main() {
  late _FakeSync sync;
  late InMemoryProjectRepository repo;

  const loading = ValueKey('onboarding-gate-loading');
  const todayTab = ValueKey('tab-today');
  const wizardTitle = 'What do you want to finish?';

  /// Pumps the app right after a first sign-in (lands on /today), without
  /// settling: the loading state has a spinner.
  Future<ProviderContainer> pumpFirstLogin(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    sync = _FakeSync();
    repo = InMemoryProjectRepository();
    final container = ProviderContainer(
      overrides: [
        featureFlagsProvider.overrideWithValue(
          const FeatureFlags(onboarding: true, focusTimer: true),
        ),
        onboardingStoreProvider.overrideWithValue(
          OnboardingStore(MemoryStringStore()),
        ),
        syncControllerProvider.overrideWith(() => sync),
        quotesApiProvider.overrideWithValue(FakeQuotesApi(quotes: const [])),
        ...signedInOverrides(),
        habitRepositoryProvider.overrideWithValue(InMemoryHabitRepository()),
        projectRepositoryProvider.overrideWithValue(repo),
        clockProvider.overrideWithValue(() => _now),
        routerProvider.overrideWith((ref) => createAppRouter(ref)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const HabitQuestApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return container;
  }

  String location(ProviderContainer c) =>
      c.read(routerProvider).routerDelegate.currentConfiguration.uri.path;

  SyncStatus synced() =>
      SyncStatus(phase: SyncPhase.synced, lastSyncedAt: _now);

  ProjectRecords existingProjects() {
    final created = DateTime.utc(2026, 11, 1);
    return ProjectRecords(
      projects: [Project(id: 'work', name: 'Work', createdAt: created)],
      timeBlocks: [
        TimeBlock(
          id: 'wb',
          projectId: 'work',
          startTime: const ClockTime(8, 0),
          endTime: const ClockTime(9, 0),
          recurrence: WeeklyRecurrence({1}),
          createdAt: created,
        ),
      ],
    );
  }

  testWidgets('a new account goes from login to the wizard, never via an '
      'empty Today', (tester) async {
    final c = await pumpFirstLogin(tester);

    // The first pull is on its way: a neutral loading state, no tabs.
    expect(find.byKey(loading), findsOneWidget);
    expect(find.byKey(todayTab), findsNothing);

    sync.emit(const SyncStatus(phase: SyncPhase.syncing));
    await tester.pump();
    expect(find.byKey(loading), findsOneWidget);
    expect(find.byKey(todayTab), findsNothing);

    // The server answered: no projects. Straight to the wizard.
    sync.emit(synced());
    await tester.pump();
    expect(find.byKey(todayTab), findsNothing);
    await tester.pump();
    expect(find.byKey(todayTab), findsNothing);
    await tester.pumpAndSettle();
    expect(location(c), '/welcome');
    expect(find.text(wizardTitle), findsOneWidget);
  });

  testWidgets('an existing account on a new device waits for its pull and '
      'never sees the wizard', (tester) async {
    final c = await pumpFirstLogin(tester);
    expect(find.byKey(loading), findsOneWidget);
    sync.emit(const SyncStatus(phase: SyncPhase.syncing));
    await tester.pump();

    // The pull brings the projects, then the run reports synced.
    await repo.applyRemote(existingProjects());
    await tester.pump();
    expect(find.text(wizardTitle), findsNothing);
    sync.emit(synced());
    await tester.pumpAndSettle();

    expect(location(c), '/today');
    expect(find.byKey(todayTab), findsOneWidget);
    expect(find.byKey(loading), findsNothing);
    expect(find.text(wizardTitle), findsNothing);
  });

  testWidgets('offline first sync: the app, not the wizard', (tester) async {
    final c = await pumpFirstLogin(tester);
    sync.emit(const SyncStatus(phase: SyncPhase.offline));
    await tester.pumpAndSettle();
    expect(location(c), '/today');
    expect(find.byKey(todayTab), findsOneWidget);
    expect(find.text(wizardTitle), findsNothing);
  });

  testWidgets('the loading state is bounded', (tester) async {
    final c = await pumpFirstLogin(tester);
    sync.emit(const SyncStatus(phase: SyncPhase.syncing));
    await tester.pump();
    expect(find.byKey(loading), findsOneWidget);

    await tester.pump(OnboardingGate.maxWait);
    // Still syncing (the sync indicator spins): pump frames, not settle.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(loading), findsNothing);
    expect(find.byKey(todayTab), findsOneWidget);
    expect(location(c), '/today');

    // A slow pull that brings projects keeps the user in the app.
    await repo.applyRemote(existingProjects());
    sync.emit(synced());
    await tester.pumpAndSettle();
    expect(location(c), '/today');
    expect(find.text(wizardTitle), findsNothing);
  });

  test('the gate decides from the first pull', () {
    final container = ProviderContainer(
      overrides: [
        featureFlagsProvider.overrideWithValue(
          const FeatureFlags(onboarding: true),
        ),
        onboardingStoreProvider.overrideWithValue(
          OnboardingStore(MemoryStringStore()),
        ),
        syncControllerProvider.overrideWith(() => sync = _FakeSync()),
        ...signedInOverrides(),
        projectRepositoryProvider.overrideWithValue(
          InMemoryProjectRepository(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(onboardingGateProvider, (_, _) {});
    addTearDown(sub.close);

    expect(sub.read(), OnboardingGateState.pending);
    sync.emit(const SyncStatus(phase: SyncPhase.error));
    expect(sub.read(), OnboardingGateState.app);
    sync.emit(synced());
    expect(sub.read(), OnboardingGateState.wizard);
    expect(container.read(onboardingNeededProvider), isTrue);
  });
}
