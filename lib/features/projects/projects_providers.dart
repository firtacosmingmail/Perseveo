/// Riverpod providers for the projects feature (see docs/PROJECTS.md).
///
/// `main.dart` overrides [projectRepositoryProvider] with a
/// `HiveProjectRepository`; tests override it with
/// `InMemoryProjectRepository` (the test helpers do this by default).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sync/string_store.dart';
import '../../domain/providers.dart';
import 'data/bad_day_store.dart';
import 'data/missed_block_prompt_store.dart';
import 'data/project_repository.dart';
import 'domain/goal_progress.dart';
import 'domain/project_events.dart';
import 'domain/project_service.dart';
import 'domain/sessions.dart';
import 'models/consistent_action.dart';
import 'models/goal.dart';
import 'models/plan_task.dart';
import 'models/project.dart';
import 'models/projects_data.dart';
import 'models/session.dart';
import 'models/time_block.dart';

/// Storage. Must be overridden (see `main.dart` / tests).
final projectRepositoryProvider = Provider<ProjectRepository>(
  (ref) => throw UnimplementedError(
    'projectRepositoryProvider must be overridden in ProviderScope',
  ),
);

/// The single [ProjectService]; use it for every mutation.
final projectServiceProvider = Provider<ProjectService>((ref) {
  final service = ProjectService(
    ref.watch(projectRepositoryProvider),
    now: ref.watch(clockProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Every visible record (updates on each change).
final projectsDataProvider = StreamProvider<ProjectsData>(
  (ref) => ref.watch(projectRepositoryProvider).watchData(),
);

/// All projects, including archived, oldest first.
final projectsProvider = Provider<AsyncValue<List<Project>>>(
  (ref) => ref.watch(projectsDataProvider).whenData((d) => d.projects),
);

/// Non-archived projects.
final activeProjectsProvider = Provider<AsyncValue<List<Project>>>(
  (ref) => ref
      .watch(projectsProvider)
      .whenData((all) => all.where((p) => !p.archived).toList()),
);

/// Archived projects.
final archivedProjectsProvider = Provider<AsyncValue<List<Project>>>(
  (ref) => ref
      .watch(projectsProvider)
      .whenData((all) => all.where((p) => p.archived).toList()),
);

final projectByIdProvider = Provider.family<AsyncValue<Project?>, String>(
  (ref, id) => ref.watch(projectsDataProvider).whenData((d) => d.project(id)),
);

/// A project's goals, oldest first.
final goalsOfProjectProvider =
    Provider.family<AsyncValue<List<Goal>>, String>(
  (ref, projectId) =>
      ref.watch(projectsDataProvider).whenData((d) => d.goalsOf(projectId)),
);

final goalByIdProvider = Provider.family<AsyncValue<Goal?>, String>(
  (ref, id) => ref.watch(projectsDataProvider).whenData((d) => d.goal(id)),
);

/// A goal's plan, in `position` order.
final planTasksOfGoalProvider =
    Provider.family<AsyncValue<List<PlanTask>>, String>(
  (ref, goalId) =>
      ref.watch(projectsDataProvider).whenData((d) => d.planTasksOf(goalId)),
);

/// A goal's consistent actions (text items), in `sortOrder` order.
final consistentActionsOfGoalProvider =
    Provider.family<AsyncValue<List<ConsistentAction>>, String>(
  (ref, goalId) => ref
      .watch(projectsDataProvider)
      .whenData((d) => d.consistentActionsOf(goalId)),
);

/// A project's time blocks, oldest first.
final timeBlocksOfProjectProvider =
    Provider.family<AsyncValue<List<TimeBlock>>, String>(
  (ref, projectId) =>
      ref.watch(projectsDataProvider).whenData((d) => d.timeBlocksOf(projectId)),
);

final timeBlockByIdProvider = Provider.family<AsyncValue<TimeBlock?>, String>(
  (ref, id) =>
      ref.watch(projectsDataProvider).whenData((d) => d.timeBlock(id)),
);

/// Plan progress for display only (never drives the status).
final planProgressProvider =
    Provider.family<({int done, int total}), String>((ref, goalId) {
  final tasks = ref.watch(planTasksOfGoalProvider(goalId)).value ?? [];
  return (done: tasks.where((t) => t.done).length, total: tasks.length);
});

/// A goal's progress toward its date (countdown, sessions done of needed,
/// hours bank; `domain/goal_progress.dart`), or `null` while loading or for
/// an unknown goal. Recomputed on every projects write (attended marks,
/// overrides, time blocks, focus sessions: the repository emits a new
/// snapshot for each, local or synced) and on day change ([todayProvider]).
final goalProgressProvider = Provider.family<GoalProgress?, String>((
  ref,
  goalId,
) {
  final data = ref.watch(projectsDataProvider).value;
  ref.watch(todayProvider);
  final goal = data?.goal(goalId);
  if (data == null || goal == null) return null;
  return goalProgress(
    goal,
    data,
    ref.read(projectRepositoryProvider).getAllFocusSessionRecords(),
    now: ref.read(clockProvider)(),
  );
});

/// The progress of the goals counted down to on Today and on the widgets
/// ([countdownGoals]: active, not done, deadline today or later, soonest
/// first). Empty while loading.
final countdownProgressProvider = Provider<List<GoalProgress>>((ref) {
  final data = ref.watch(projectsDataProvider).value;
  final today = ref.watch(todayProvider);
  if (data == null) return const [];
  final focus = ref.read(projectRepositoryProvider).getAllFocusSessionRecords();
  final now = ref.read(clockProvider)();
  return [
    for (final g in countdownGoals(data, today))
      goalProgress(g, data, focus, now: now),
  ];
});

/// A date range for [sessionsProvider]; bounds are normalised to dates
/// and inclusive. Optional [projectId] / [timeBlockId] narrow the result.
typedef SessionQuery = ({
  DateTime from,
  DateTime to,
  String? projectId,
  String? timeBlockId,
});

/// Every session in the query's range (all projects, archived included),
/// with attended marks, sorted by date and start time. Pass
/// `dateOnly(...)` bounds so the family key is stable.
final sessionsProvider =
    Provider.family<AsyncValue<List<Session>>, SessionQuery>((ref, q) {
  return ref.watch(projectsDataProvider).whenData((d) {
    final all = sessionsInRange(d, from: q.from, to: q.to);
    return all
        .where((s) =>
            (q.projectId == null || s.projectId == q.projectId) &&
            (q.timeBlockId == null || s.timeBlockId == q.timeBlockId))
        .toList();
  });
});

/// Today's sessions (all projects).
final todaySessionsProvider = Provider<AsyncValue<List<Session>>>((ref) {
  final today = ref.watch(todayProvider);
  return ref.watch(sessionsProvider(
      (from: today, to: today, projectId: null, timeBlockId: null)));
});

/// Local projects changes (after persistence).
final projectChangesProvider = Provider<Stream<ProjectChangeEvent>>(
  (ref) => ref.watch(projectServiceProvider).changes,
);

/// Changes that arrived through sync or a local wipe.
final remoteProjectChangesProvider = Provider<Stream<ProjectChangeEvent>>(
  (ref) => ref.watch(projectServiceProvider).remoteChanges,
);

/// Attended marks set / removed by the user (XP).
final sessionAttendanceEventsProvider =
    Provider<Stream<SessionAttendanceEvent>>(
  (ref) => ref.watch(projectServiceProvider).attendanceEvents,
);

/// The sessions the missed-block sheet was already offered for on app open
/// (device-local). `main.dart` overrides it with a hive-backed store.
final missedBlockPromptStoreProvider = Provider<MissedBlockPromptStore>(
  (ref) => MissedBlockPromptStore(MemoryStringStore()),
);

/// The bad-day kit's old device-only box (`bad_day_kit`), read as a
/// fallback until it is migrated into synced records. `main.dart` overrides
/// it with the hive-backed store.
final badDayLegacyStoreProvider = Provider<StringStore>(
  (ref) => MemoryStringStore(),
);

/// The bad-day kit's memory (prompts shown, fresh starts taken), synced as
/// plan prompts records (docs/PROJECTS.md "Bad-day kit").
final badDayStoreProvider = Provider<BadDayStore>(
  (ref) => BadDayStore(
    ref.watch(projectServiceProvider),
    ref.watch(badDayLegacyStoreProvider),
  ),
);

/// The day of the last fresh start taken on any device of the account
/// (sessions that did not happen before it are hidden), or `null`.
/// Recomputed on every projects write, local or pulled by sync.
final freshStartProvider = NotifierProvider<FreshStartNotifier, DateTime?>(
  FreshStartNotifier.new,
);

class FreshStartNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    ref.watch(projectsDataProvider);
    return ref.watch(badDayStoreProvider).freshStart;
  }

  /// Takes a fresh start on [day].
  Future<void> take(DateTime day) async {
    await ref.read(badDayStoreProvider).setFreshStart(day);
    state = ref.read(badDayStoreProvider).freshStart;
  }
}
