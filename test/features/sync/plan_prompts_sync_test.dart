import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/core/utils/dates.dart';
import 'package:habit_quest/data/remote/api_exception.dart';
import 'package:habit_quest/data/remote/fake_habit_quest_api.dart';
import 'package:habit_quest/data/remote/remote_models.dart';
import 'package:habit_quest/data/sync/change_recorder.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/projects/data/bad_day_store.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/domain/bad_day.dart';
import 'package:habit_quest/features/projects/models/clock_time.dart';
import 'package:habit_quest/features/projects/models/goal.dart';
import 'package:habit_quest/features/projects/models/plan_prompt.dart';
import 'package:habit_quest/features/projects/models/project.dart';
import 'package:habit_quest/features/projects/models/time_block.dart';
import 'package:habit_quest/features/sync/sync_engine.dart';

import 'sync_harness.dart';

/// The bad-day kit's memory syncs across devices (docs/PROJECTS.md
/// "Bad-day kit"): a prompt seen on one device is not shown on another,
/// and a fresh start hides earlier sessions everywhere.
void main() {
  late TestClock clock;
  late FakeHabitQuestApi server;

  setUp(() {
    clock = TestClock();
    server = FakeHabitQuestApi();
  });

  Device device(String name) => Device(name, clock: clock, api: server);

  BadDayStore storeOf(Device d, [StringStore? legacy]) =>
      BadDayStore(d.projects, legacy ?? MemoryStringStore());

  /// A project with a goal and a weekday block, created on Monday 5 Jan
  /// 2026 (nothing attended).
  Future<({Project project, Goal goal, TimeBlock block})> seed(
    Device d,
  ) async {
    clock.advance();
    final p = await d.projects.createProject(name: 'Thesis');
    final g = await d.projects.createGoal(
      projectId: p.id,
      title: 'Draft',
      deadline: DateTime(2026, 3, 31),
    );
    final b = await d.projects.createTimeBlock(
      projectId: p.id,
      startTime: const ClockTime(6, 0),
      endTime: const ClockTime(7, 0),
      recurrence: WeeklyRecurrence({1, 2, 3, 4, 5}),
    );
    await pumpEventQueue();
    return (project: p, goal: g, block: b);
  }

  BadDayPrompt? next(Device d, BadDayStore store) => nextBadDayPrompt(
    d.projects.data,
    now: clock(),
    hasFocusSession: (_, _) => false,
    wasShown: store.wasShown,
    freshStart: store.freshStart,
  );

  Future<void> markShown(BadDayStore store, BadDayPrompt p) => switch (p) {
    ShrinkOfferPrompt(:final projectId) =>
      store.markShown(p.id, projectId: projectId),
    CheckInPrompt(:final goal) => store.markShown(p.id, goalId: goal.id),
    FreshStartPrompt(:final offer) =>
      store.markShown(p.id, goalId: offer.goal?.id),
  };

  test('push: plan prompts go after projects and goals, through their own '
      'function', () async {
    final a = device('A');
    final s = await seed(a);
    final store = storeOf(a);
    await store.markShown('checkin|${s.goal.id}', goalId: s.goal.id);
    await store.setFreshStart(DateTime(2026, 1, 5));
    await a.sync();

    final posts = [
      for (final c in server.calls)
        if (c.startsWith('POST')) c,
    ];
    expect(posts.last, 'POST plan-prompts/batch');
    expect(
      posts.indexOf('POST plan-prompts/batch'),
      greaterThan(posts.indexOf('POST goals/batch')),
    );
    final stored = server.projectRecords(ProjectResource.planPrompts);
    expect(stored.keys.toSet(), {
      PlanPrompt.idFor('checkin|${s.goal.id}'),
      PlanPrompt.idFor('fresh_start|2026-01-05'),
    });
    expect(
      stored[PlanPrompt.idFor('checkin|${s.goal.id}')]!.json['goalId'],
      s.goal.id,
    );
    expect(a.queue.isEmpty, isTrue);
  });

  test('a prompt seen on device A is not shown on device B after a pull',
      () async {
    final a = device('A');
    await seed(a);
    await a.sync();
    final b = device('B');
    await b.sync();

    // Two weeks later: both devices would offer the same prompt.
    clock.now = DateTime(2026, 1, 16, 10);
    final storeA = storeOf(a);
    final storeB = storeOf(b);
    final offeredA = next(a, storeA)!;
    expect(next(b, storeB)!.id, offeredA.id);

    // A shows it (remembered before the sheet opens), then syncs.
    await markShown(storeA, offeredA);
    await a.sync();
    expect(storeB.wasShown(offeredA.id), isFalse);

    final report = await b.sync();
    expect(report.pulledProjectRecords, greaterThanOrEqualTo(1));
    expect(storeB.wasShown(offeredA.id), isTrue);
    expect(next(b, storeB)?.id, isNot(offeredA.id));
    // Pulled, not re-queued; announced so the UI refreshes.
    expect(b.queue.isEmpty, isTrue);
    expect(
      b.remoteProjectEvents.where((e) => e.kind == ProjectEntityKind.planPrompt),
      isNotEmpty,
    );
  });

  test('the check-in answer given on A reaches B; seeing it on both devices '
      'merges into one record', () async {
    final a = device('A');
    final s = await seed(a);
    await a.sync();
    final b = device('B');
    await b.sync();
    final key = 'checkin|${s.goal.id}';

    // Both devices show the check-in while offline.
    clock.advance();
    await storeOf(a).markShown(key, goalId: s.goal.id);
    clock.advance();
    await storeOf(b).markShown(key, goalId: s.goal.id);
    clock.advance();
    await storeOf(a).answer(key, 'keep_going');

    await a.sync();
    await b.sync();
    await a.sync();
    expect(server.projectRecords(ProjectResource.planPrompts), hasLength(1));
    expect(a.projects.planPromptOf(key)!.choice, 'keep_going');
    expect(b.projects.planPromptOf(key)!.choice, 'keep_going');
  });

  test('a fresh start taken on A hides the earlier sessions on B', () async {
    final a = device('A');
    await seed(a);
    await a.sync();
    final b = device('B');
    await b.sync();

    // Monday 12 Jan: last week's sessions did not happen.
    clock.now = DateTime(2026, 1, 12, 10);
    final storeB = storeOf(b);
    int toTuck(Device d, BadDayStore s) => sessionsToTuckAway(
      d.projects.data,
      now: clock(),
      hasFocusSession: (_, _) => false,
      freshStart: s.freshStart,
    );
    expect(toTuck(b, storeB), greaterThan(0));
    expect(storeB.freshStart, isNull);

    await storeOf(a).setFreshStart(dateOnly(clock()));
    await a.sync();
    await b.sync();

    expect(storeB.freshStart, DateTime(2026, 1, 12));
    expect(hiddenByFreshStart(DateTime(2026, 1, 9), storeB.freshStart), isTrue);
    expect(hiddenByFreshStart(DateTime(2026, 1, 12), storeB.freshStart), isFalse);
    expect(toTuck(b, storeB), 0);
    // The Monday fresh-start offer is not made on B any more either.
    final offered = next(b, storeB);
    expect(offered, isNot(isA<FreshStartPrompt>()));
  });

  test('the one-time migration uploads the device-only state', () async {
    final a = device('A');
    final s = await seed(a);
    await a.sync();
    final legacy = MemoryStringStore({
      'shown:checkin|${s.goal.id}': '1',
      'shown:fresh|monday|2026-01-05': '1',
      'fresh_start': '2026-01-05',
    });
    expect(await storeOf(a, legacy).migrateLegacy(now: clock()), 3);
    await a.sync();
    expect(server.projectRecords(ProjectResource.planPrompts), hasLength(3));

    final b = device('B');
    await b.sync();
    final storeB = storeOf(b);
    expect(storeB.wasShown('checkin|${s.goal.id}'), isTrue);
    expect(storeB.wasShown('fresh|monday|2026-01-05'), isTrue);
    expect(storeB.freshStart, DateTime(2026, 1, 5));
  });

  test('a backend without plan-prompts yet: the rest syncs, the prompts '
      'wait without an error and go out once it exists', () async {
    final old = _OldBackend();
    final a = Device('A', clock: clock, api: old);
    final s = await seed(a);
    await storeOf(a).markShown('checkin|${s.goal.id}', goalId: s.goal.id);
    final report = await a.sync();
    expect(report.issues, isEmpty);
    expect(old.projectRecords(ProjectResource.goals), hasLength(1));
    expect(
      a.queue.entries.map((e) => (e.type, e.hasError)),
      [(SyncEntityType.planPrompt, false)],
    );

    old.deployed = true;
    await a.sync();
    expect(a.queue.isEmpty, isTrue);
    expect(old.projectRecords(ProjectResource.planPrompts), hasLength(1));
  });

  group('account switch', () {
    test('first login adopts the prompts recorded before any account',
        () async {
      final a = device('A');
      final s = await seed(a);
      await storeOf(a).markShown('checkin|${s.goal.id}', goalId: s.goal.id);
      await a.queue.clear(); // pre-sync data: nothing queued

      expect(await a.engine.prepareForUser('u1'), AccountChange.claimed);
      expect(
        a.queue.entries.map((e) => e.type),
        contains(SyncEntityType.planPrompt),
      );
      await a.engine.sync('u1');
      expect(server.projectRecords(ProjectResource.planPrompts), hasLength(1));
    });

    test("another account neither receives nor sees the previous account's "
        'prompts and fresh start', () async {
      final serverU2 = FakeHabitQuestApi();
      final a = device('A');
      final s = await seed(a);
      final store = storeOf(a);
      await store.markShown('checkin|${s.goal.id}', goalId: s.goal.id);
      await store.setFreshStart(DateTime(2026, 1, 5));
      await a.sync(user: 'u1');

      a.api = serverU2;
      expect(await a.engine.prepareForUser('u2'), AccountChange.switched);
      await a.engine.sync('u2');

      expect(serverU2.projectRecords(ProjectResource.planPrompts), isEmpty);
      expect(a.projectRepo.getAllPlanPromptRecords(), isEmpty);
      expect(store.wasShown('checkin|${s.goal.id}'), isFalse);
      expect(store.freshStart, isNull);

      // Back to u1: its prompts come back from the server.
      a.api = server;
      expect(await a.engine.prepareForUser('u1'), AccountChange.switched);
      await a.engine.sync('u1');
      expect(store.wasShown('checkin|${s.goal.id}'), isTrue);
      expect(store.freshStart, DateTime(2026, 1, 5));
    });
  });
}

/// A server where the `plan-prompts` function is not deployed (yet): 404.
class _OldBackend extends FakeHabitQuestApi {
  bool deployed = false;

  static const _missing = ApiException(
    status: 404,
    code: ApiException.notFound,
    message: 'Requested function was not found',
  );

  @override
  Future<DeltaPage<RemoteProjectRecord>> listProjectRecords(
    ProjectResource resource, {
    DateTime? since,
  }) {
    if (!deployed && resource == ProjectResource.planPrompts) throw _missing;
    return super.listProjectRecords(resource, since: since);
  }

  @override
  Future<List<BatchItemResult<RemoteProjectRecord>>> batchProjectRecords(
    ProjectResource resource,
    List<RemoteProjectRecord> records,
  ) {
    if (!deployed && resource == ProjectResource.planPrompts) throw _missing;
    return super.batchProjectRecords(resource, records);
  }
}
