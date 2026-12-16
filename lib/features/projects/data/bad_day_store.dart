import 'dart:developer' as developer;

import '../../../core/utils/dates.dart';
import '../../../data/sync/string_store.dart';
import '../domain/project_service.dart';
import '../models/plan_prompt.dart';

/// The bad-day kit's memory (docs/PROJECTS.md "Bad-day kit"): which prompts
/// were already shown (`BadDayPrompt.id`: a lighter plan per run of
/// sessions, the check-in per goal, a fresh start per boundary) and the
/// day of the last fresh start taken.
///
/// Stored as synced [PlanPrompt] records through [ProjectService], so a
/// prompt seen on one device is not shown again on another, and a fresh
/// start hides earlier sessions on every device of the account.
///
/// Before sync (app 1.0.3 and earlier) this lived only on the device, in
/// the `bad_day_kit` box ([legacy]). [migrateLegacy] copies it into
/// records once; until it has run, the old keys are still read as a
/// fallback.
class BadDayStore {
  static const boxName = 'bad_day_kit';

  static const _shownPrefix = 'shown:';

  /// An id of an unknown shape (never synced; not expected in practice).
  static const _localPrefix = 'local:';
  static const _freshStartKey = 'fresh_start';

  /// Set once the old keys were copied into records (value: the version).
  static const migratedKey = 'migrated_to_plan_prompts';

  final ProjectService _service;
  final StringStore _legacy;

  BadDayStore(this._service, this._legacy);

  bool get _migrated => _legacy.get(migratedKey) != null;

  bool wasShown(String promptId) =>
      _service.wasPlanPromptShown(promptId) ||
      (!_migrated && _legacy.get('$_shownPrefix$promptId') != null) ||
      _legacy.get('$_localPrefix$promptId') != null;

  /// Remembers [promptId] as shown (synced). [projectId] / [goalId] are the
  /// project / goal the prompt is about.
  Future<void> markShown(
    String promptId, {
    String? projectId,
    String? goalId,
  }) async {
    final stored = await _service.markPlanPromptShown(
      promptId,
      projectId: projectId,
      goalId: goalId,
    );
    // An id the server would refuse: remember it on this device only.
    if (!stored) await _legacy.put('$_localPrefix$promptId', '1');
  }

  /// Stores the answer of a shown prompt (the check-in's choice).
  Future<void> answer(String promptId, String choice) =>
      _service.answerPlanPrompt(promptId, choice);

  /// The day the last fresh start was taken (sessions that did not happen
  /// before it are hidden), on any device of the account, or `null`.
  DateTime? get freshStart {
    final synced = _service.freshStart;
    final old = _migrated ? null : _legacyFreshStart;
    if (synced == null) return old;
    if (old == null) return synced;
    return old.isAfter(synced) ? old : synced;
  }

  DateTime? get _legacyFreshStart {
    final v = _legacy.get(_freshStartKey);
    if (v == null) return null;
    try {
      return parseDateKey(v);
    } on FormatException {
      return null;
    }
  }

  Future<void> setFreshStart(DateTime day) => _service.takeFreshStart(day);

  /// One-time, idempotent copy of the device-only state into synced
  /// records (shown prompts, the last fresh start), so the user does not see
  /// those prompts again after updating. Records that already exist (e.g.
  /// pulled from another device) are kept as they are; the ids come from
  /// the keys, so two devices that migrate the same prompt write the same
  /// record. The old keys are left in place (harmless) and the marker is
  /// written last. Returns the number of records written.
  Future<int> migrateLegacy({DateTime? now}) async {
    if (_migrated) return 0;
    final at = now ?? DateTime.now();
    final records = <PlanPrompt>[];
    for (final key in _legacy.keys) {
      if (!key.startsWith(_shownPrefix)) continue;
      final id = key.substring(_shownPrefix.length);
      final refs = _refsOf(id);
      final p = PlanPrompt.shown(
        id,
        at: at,
        projectId: refs.projectId,
        goalId: refs.goalId,
      );
      if (p == null) {
        developer.log('Keeping unknown bad-day prompt $id local',
            name: 'BadDayStore');
        await _legacy.put('$_localPrefix$id', '1');
        continue;
      }
      records.add(p);
    }
    final fresh = _legacyFreshStart;
    if (fresh != null) records.add(PlanPrompt.freshStartTaken(fresh, at: at));
    final written = await _service.addPlanPrompts(records);
    await _legacy.put(migratedKey, '1');
    return written;
  }

  /// The project / goal a prompt id refers to, when it is known here (the
  /// server checks them).
  ({String? projectId, String? goalId}) _refsOf(String promptId) {
    final parts = promptId.split('|');
    final data = _service.repository;
    String? project(String id) =>
        data.getProjectRecord(id) != null ? id : null;
    String? goal(String id) => data.getGoalRecord(id) != null ? id : null;
    return switch (parts) {
      ['shrink', final p, ...] => (projectId: project(p), goalId: null),
      ['checkin', final g] => (projectId: null, goalId: goal(g)),
      ['fresh', '4w', final g] => (projectId: null, goalId: goal(g)),
      _ => (projectId: null, goalId: null),
    };
  }

  /// Empties the old device-only box (not the synced records).
  Future<void> clear() => _legacy.clear();
}
