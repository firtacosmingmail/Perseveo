import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_quest/data/remote/remote_models.dart';
import 'package:habit_quest/data/sync/change_recorder.dart';
import 'package:habit_quest/data/sync/string_store.dart';
import 'package:habit_quest/features/projects/data/bad_day_store.dart';
import 'package:habit_quest/features/projects/data/hive_project_repository.dart';
import 'package:habit_quest/features/projects/data/project_repository.dart';
import 'package:habit_quest/features/projects/domain/project_service.dart';
import 'package:habit_quest/features/projects/models/plan_prompt.dart';
import 'package:habit_quest/features/projects/projects_providers.dart';
import 'package:habit_quest/features/sync/remote_mapping.dart';
import 'package:hive_ce/hive.dart';

import 'helpers.dart';

class _Recorder implements ChangeRecorder {
  final calls = <(SyncEntityType, String)>[];
  @override
  Future<void> recordChange(SyncEntityType type, String id) async =>
      calls.add((type, id));
}

const _p = '7b0e1c2d-3e4f-4a5b-8c6d-7e8f9a0b1c2d';
const _g = '6a3c1c2d-3e4f-4a5b-8c6d-7e8f9a0b1c2d';
const _b = '8c1f2d3e-4f5a-4b6c-8d7e-9f0a1b2c3d4e';
final _at = DateTime.utc(2026, 12, 16, 9);

void main() {
  group('PlanPrompt', () {
    test('the id is derived from the key (same on every device)', () {
      final a = PlanPrompt.shown('checkin|$_g', at: _at, goalId: _g)!;
      final b = PlanPrompt.shown(
        'checkin|$_g',
        at: _at.add(const Duration(days: 1)),
      )!;
      expect(a.id, b.id);
      expect(a.id, PlanPrompt.idFor('checkin|$_g'));
      expect(
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-'
                r'[0-9a-f]{12}$')
            .hasMatch(a.id),
        isTrue,
        reason: 'a lower-case UUID v5',
      );
      expect(PlanPrompt.idFor('checkin|other'), isNot(a.id));
    });

    test('kinds come from the BadDayPrompt ids; unknown shapes are refused',
        () {
      expect(
        PlanPrompt.shown('shrink|$_p|$_b|2026-12-14', at: _at)!.kind,
        PlanPromptKind.shrink,
      );
      expect(
        PlanPrompt.shown('fresh|monday|2026-12-14', at: _at)!.kind,
        PlanPromptKind.fresh,
      );
      expect(
        PlanPrompt.shown('fresh|4w|$_g', at: _at)!.kind,
        PlanPromptKind.fresh,
      );
      expect(PlanPrompt.shown('nudge|x', at: _at), isNull);
      expect(PlanPrompt.shown('checkin', at: _at), isNull);
      expect(PlanPrompt.shown('checkin|has space', at: _at), isNull);
      // A fresh start taken is not a "shown" prompt.
      expect(PlanPrompt.shown('fresh_start|2026-12-14', at: _at), isNull);
      final f = PlanPrompt.freshStartTaken(DateTime(2026, 12, 14, 18), at: _at);
      expect(f.promptKey, 'fresh_start|2026-12-14');
      expect(f.freshStartOn, DateTime(2026, 12, 14));
      expect(PlanPrompt.isValidKey(f.promptKey), isTrue);
    });

    test('JSON round-trip (the contract shape) and the remote record', () {
      final p = PlanPrompt.shown('checkin|$_g', at: _at, goalId: _g)!
          .copyWith(
            choice: () => 'keep_going',
            updatedAt: _at.add(const Duration(minutes: 1)),
          );
      final json = p.toJson();
      expect(json, {
        'id': p.id,
        'promptKey': 'checkin|$_g',
        'kind': 'checkin',
        'projectId': null,
        'goalId': _g,
        'choice': 'keep_going',
        'freshStartOn': null,
        'createdAt': '2026-12-16T09:00:00.000Z',
        'updatedAt': '2026-12-16T09:01:00.000Z',
        'deletedAt': null,
      });
      expect(PlanPrompt.fromJson(json), p);
      final f = PlanPrompt.freshStartTaken(DateTime(2026, 12, 14), at: _at);
      expect(f.toJson()['kind'], 'fresh_start');
      expect(f.toJson()['freshStartOn'], '2026-12-14');
      expect(PlanPrompt.fromJson(f.toJson()), f);
      expect(
        () => PlanPrompt.fromJson({...json, 'kind': 'nudge'}),
        throwsFormatException,
      );

      final remote = RemoteProjectRecord.fromJson(
        ProjectResource.planPrompts,
        json,
      );
      expect(remote.id, p.id);
      expect(remote.resource.function, 'plan-prompts');
      expect(projectRecordsFromRemote([remote]).planPrompts, [p]);
    });
  });

  group('HiveProjectRepository', () {
    late Directory tmp;

    setUpAll(() {
      tmp = Directory.systemTemp.createTempSync('habit_quest_plan_prompts');
      Hive.init(tmp.path);
    });

    tearDownAll(() async {
      await Hive.close();
      tmp.deleteSync(recursive: true);
    });

    test('plan prompts persist across reopen and are recorded for sync',
        () async {
      final recorder = _Recorder();
      var repo = await HiveProjectRepository.open(
        boxPrefix: 'pp_',
        recorder: recorder,
      );
      final shown = PlanPrompt.shown('checkin|$_g', at: _at, goalId: _g)!;
      final fresh = PlanPrompt.freshStartTaken(DateTime(2026, 12, 14), at: _at);
      await repo.save(ProjectRecords(planPrompts: [shown, fresh]));
      expect(recorder.calls, [
        (SyncEntityType.planPrompt, shown.id),
        (SyncEntityType.planPrompt, fresh.id),
      ]);
      await repo.close();

      repo = await HiveProjectRepository.open(boxPrefix: 'pp_');
      expect(repo.getPlanPromptRecord(shown.id), shown);
      expect(repo.getPlanPromptRecord(fresh.id), fresh);
      expect(repo.getAllPlanPromptRecords(), hasLength(2));
      await repo.clearAll();
      expect(repo.getAllPlanPromptRecords(), isEmpty);
      await repo.close();
    });
  });

  group('BadDayStore', () {
    late InMemoryProjectRepository repo;
    late ProjectService service;
    var now = DateTime(2026, 12, 16, 9);

    setUp(() {
      now = DateTime(2026, 12, 16, 9);
      repo = InMemoryProjectRepository(
        seed: ProjectRecords(
          projects: [project(_p)],
          goals: [goal(_g, projectId: _p, deadline: DateTime(2027, 1, 31))],
        ),
      );
      service = ProjectService(repo, now: () => now);
    });

    tearDown(() => service.dispose());

    test('markShown, answer and fresh starts are synced records', () async {
      final store = BadDayStore(service, MemoryStringStore());
      expect(store.wasShown('checkin|$_g'), isFalse);
      await store.markShown('checkin|$_g', goalId: _g);
      expect(store.wasShown('checkin|$_g'), isTrue);
      final shown = service.planPromptOf('checkin|$_g')!;
      expect(shown.goalId, _g);
      // Shown once: a second mark keeps the record.
      now = now.add(const Duration(minutes: 1));
      await store.markShown('checkin|$_g', goalId: _g);
      expect(service.planPromptOf('checkin|$_g'), shown);

      await store.answer('checkin|$_g', 'lighter');
      final answered = service.planPromptOf('checkin|$_g')!;
      expect(answered.choice, 'lighter');
      expect(answered.updatedAt.isAfter(shown.updatedAt), isTrue);

      // An unknown project is not referenced (the server would refuse it).
      await store.markShown('shrink|other|$_b|2026-12-14', projectId: 'other');
      expect(service.planPromptOf('shrink|other|$_b|2026-12-14')!.projectId,
          isNull);

      expect(store.freshStart, isNull);
      await store.setFreshStart(DateTime(2026, 12, 14));
      await store.setFreshStart(DateTime(2026, 12, 16));
      expect(store.freshStart, DateTime(2026, 12, 16));
      // Each fresh start is its own fact: the latest wins.
      expect(
        repo
            .getAllPlanPromptRecords()
            .where((p) => p.kind == PlanPromptKind.freshStart),
        hasLength(2),
      );
    });

    test('the one-time migration moves the device-only state into records, '
        'once', () async {
      final legacy = MemoryStringStore({
        'shown:shrink|$_p|$_b|2026-12-01': '1',
        'shown:checkin|$_g': '1',
        'shown:fresh|monday|2026-12-14': '1',
        'shown:fresh|4w|$_g': '1',
        'fresh_start': '2026-12-14',
      });
      final store = BadDayStore(service, legacy);

      // Before migrating, the old keys are read as a fallback.
      expect(store.wasShown('checkin|$_g'), isTrue);
      expect(store.wasShown('fresh|monday|2026-12-07'), isFalse);
      expect(store.freshStart, DateTime(2026, 12, 14));
      expect(repo.getAllPlanPromptRecords(), isEmpty);

      expect(await store.migrateLegacy(now: now), 5);
      expect(legacy.get(BadDayStore.migratedKey), isNotNull);
      final shrink = service.planPromptOf('shrink|$_p|$_b|2026-12-01')!;
      expect(shrink.kind, PlanPromptKind.shrink);
      expect(shrink.projectId, _p);
      expect(service.planPromptOf('checkin|$_g')!.goalId, _g);
      expect(service.planPromptOf('fresh|4w|$_g')!.goalId, _g);
      expect(service.planPromptOf('fresh|monday|2026-12-14')!.goalId, isNull);
      expect(service.freshStart, DateTime(2026, 12, 14));

      // The prompts stay hidden, now from the records.
      for (final id in [
        'shrink|$_p|$_b|2026-12-01',
        'checkin|$_g',
        'fresh|monday|2026-12-14',
        'fresh|4w|$_g',
      ]) {
        expect(store.wasShown(id), isTrue, reason: id);
      }
      expect(store.freshStart, DateTime(2026, 12, 14));

      // Idempotent: a second run (next app start) writes nothing.
      final before = repo.getAllPlanPromptRecords().toSet();
      expect(await store.migrateLegacy(now: now), 0);
      expect(repo.getAllPlanPromptRecords().toSet(), before);
    });

    test('the migration keeps records already pulled from another device and '
        'reads only the records afterwards', () async {
      final pulled = PlanPrompt.shown('checkin|$_g', at: _at, goalId: _g)!
          .copyWith(choice: () => 'keep_going');
      await repo.applyRemote(ProjectRecords(planPrompts: [pulled]));
      final legacy = MemoryStringStore({'shown:checkin|$_g': '1'});
      final store = BadDayStore(service, legacy);
      expect(await store.migrateLegacy(now: now), 0);
      expect(service.planPromptOf('checkin|$_g'), pulled);

      // After an account switch the records are wiped: the old keys are
      // no longer read, so the new account's own state applies.
      await service.clearLocalData();
      expect(store.wasShown('checkin|$_g'), isFalse);
    });

    test('a fresh start pulled from another device refreshes '
        'freshStartProvider', () async {
      final container = ProviderContainer(
        overrides: [projectRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      final seen = <DateTime?>[];
      container.listen(freshStartProvider, (_, v) => seen.add(v),
          fireImmediately: true);
      await pumpEventQueue();
      expect(container.read(freshStartProvider), isNull);

      await repo.applyRemote(ProjectRecords(planPrompts: [
        PlanPrompt.freshStartTaken(DateTime(2026, 12, 14), at: _at),
      ]));
      await pumpEventQueue();
      expect(container.read(freshStartProvider), DateTime(2026, 12, 14));
      expect(seen.last, DateTime(2026, 12, 14));
    });

    test('a fresh install migrates nothing and marks it done', () async {
      final legacy = MemoryStringStore();
      expect(await BadDayStore(service, legacy).migrateLegacy(), 0);
      expect(legacy.get(BadDayStore.migratedKey), isNotNull);
      expect(repo.getAllPlanPromptRecords(), isEmpty);
    });
  });
}
