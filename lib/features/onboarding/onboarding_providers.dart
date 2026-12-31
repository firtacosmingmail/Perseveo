/// Riverpod providers of the onboarding wizard (docs/PROJECTS.md
/// "Onboarding"). Behind `FeatureFlags.onboarding`.
///
/// `main.dart` overrides [onboardingStoreProvider] with a hive-backed
/// store; tests get an in-memory one.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/feature_flags.dart';
import '../../data/sync/string_store.dart';
import '../auth/auth_providers.dart';
import '../projects/projects_providers.dart';
import '../sync/sync_providers.dart';
import 'data/onboarding_store.dart';
import 'models/onboarding_draft.dart';

final onboardingStoreProvider = Provider<OnboardingStore>(
  (ref) => OnboardingStore(MemoryStringStore()),
);

/// The signed-in account id (`local` when signed out, e.g. in previews).
String _userId(AuthState auth) => switch (auth) {
  SignedIn(:final session) => session.user.id,
  _ => 'local',
};

/// The wizard's draft, saved to [onboardingStoreProvider] after every
/// change so leaving the app mid-wizard loses nothing.
final onboardingDraftProvider =
    NotifierProvider<OnboardingDraftNotifier, OnboardingDraft>(
      OnboardingDraftNotifier.new,
    );

class OnboardingDraftNotifier extends Notifier<OnboardingDraft> {
  @override
  OnboardingDraft build() {
    final user = _userId(ref.watch(authControllerProvider));
    return ref.watch(onboardingStoreProvider).draft(user) ??
        OnboardingDraft.empty;
  }

  String get _user => _userId(ref.read(authControllerProvider));

  /// Replaces the draft and saves it.
  Future<void> set(OnboardingDraft next) async {
    if (next == state) return;
    state = next;
    await ref.read(onboardingStoreProvider).saveDraft(_user, next);
  }

  /// Applies [change] to the current draft and saves it.
  Future<void> update(OnboardingDraft Function(OnboardingDraft) change) =>
      set(change(state));

  /// The plan was written: forget the draft and never show the wizard
  /// on its own again for this account.
  Future<void> complete() async {
    final store = ref.read(onboardingStoreProvider);
    await store.markDone(_user);
    await store.clearDraft(_user);
    state = OnboardingDraft.empty;
  }
}

/// The user closed the first-run wizard in this app run: do not open it
/// again until the next start (the draft is kept).
final onboardingDismissedProvider =
    NotifierProvider<OnboardingDismissedNotifier, bool>(
      OnboardingDismissedNotifier.new,
    );

class OnboardingDismissedNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void dismiss() => state = true;
}

/// What the app shell shows on the first run (see `OnboardingGate`).
enum OnboardingGateState {
  /// Not decided yet: the account has never synced on this device and its
  /// first pull is on its way. The shell shows a neutral loading state, not
  /// an empty Today that the wizard would replace a moment later.
  pending,

  /// Open the wizard (`/welcome`).
  wizard,

  /// Show the app.
  app,
}

/// The first-run decision:
/// - [OnboardingGateState.app] when the flag is off, signed out, the
///   wizard was closed in this run or finished for this account, or the
///   account has a project here (tombstones count);
/// - [OnboardingGateState.wizard] once the account has synced at least
///   once on this device (so an existing account on a new phone has
///   pulled its projects first) and still has none;
/// - [OnboardingGateState.pending] while that first pull is on its way.
///   When it cannot happen now (offline, a failed run, or no sync running
///   at all) the app is shown; the wizard can still open after a later
///   first sync. Never the wizard before the server has answered.
final onboardingGateProvider = Provider<OnboardingGateState>((ref) {
  final onboarding = ref.watch(
    featureFlagsProvider.select((f) => f.onboarding),
  );
  if (!onboarding) return OnboardingGateState.app;
  final auth = ref.watch(authControllerProvider);
  if (auth is! SignedIn) return OnboardingGateState.app;
  if (ref.watch(onboardingDismissedProvider)) return OnboardingGateState.app;
  if (ref.watch(onboardingStoreProvider).isDone(_userId(auth))) {
    return OnboardingGateState.app;
  }
  // Re-evaluated on every projects change.
  ref.watch(projectsDataProvider);
  if (ref.watch(projectRepositoryProvider).getAllProjectRecords().isNotEmpty) {
    return OnboardingGateState.app;
  }
  final sync = ref.watch(syncControllerProvider);
  if (sync.lastSyncedAt != null) return OnboardingGateState.wizard;
  if (!ref.read(syncControllerProvider.notifier).isStarted) {
    return OnboardingGateState.app;
  }
  return switch (sync.phase) {
    SyncPhase.offline || SyncPhase.error => OnboardingGateState.app,
    _ => OnboardingGateState.pending,
  };
});

/// Whether the first-run wizard should open now (see
/// [onboardingGateProvider]).
final onboardingNeededProvider = Provider<bool>(
  (ref) => ref.watch(onboardingGateProvider) == OnboardingGateState.wizard,
);
