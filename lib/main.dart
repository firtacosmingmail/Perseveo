import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

import 'app.dart';
import 'core/analytics/analytics_error_handlers.dart';
import 'core/analytics/analytics_providers.dart';
import 'core/analytics/posthog_backend.dart';
import 'core/config/feature_flags.dart';
import 'data/repositories/hive_habit_repository.dart';
import 'data/sync/string_store.dart';
import 'data/sync/sync_meta.dart';
import 'data/sync/sync_queue.dart';
import 'domain/providers.dart';
import 'features/ads/ads_bootstrap.dart';
import 'features/analytics/analytics_bootstrap.dart';
import 'features/analytics/analytics_consent.dart';
import 'features/entitlements/day_pass.dart';
import 'features/feature_flags/feature_flags_bootstrap.dart';
import 'features/feature_flags/feature_flags_controller.dart';
import 'features/focus/data/focus_local_store.dart';
import 'features/focus/focus_providers.dart';
import 'features/game/game_providers.dart';
import 'features/game/game_repository.dart';
import 'features/goal_habits/goal_habits_bootstrap.dart';
import 'features/notifications/inbox/notification_inbox_providers.dart';
import 'features/notifications/inbox/notification_inbox_store.dart';
import 'features/notifications/notifications_bootstrap.dart';
import 'features/notifications/reminder_check/reminder_check_providers.dart';
import 'features/notifications/reminder_check/reminder_check_store.dart';
import 'features/onboarding/data/onboarding_store.dart';
import 'features/onboarding/onboarding_providers.dart';
import 'features/projects/data/goal_habits_migration.dart';
import 'features/projects/data/hive_project_repository.dart';
import 'features/projects/data/bad_day_store.dart';
import 'features/projects/domain/project_service.dart';
import 'features/projects/data/missed_block_prompt_store.dart';
import 'features/projects/data/projects_storage_migration.dart';
import 'features/projects/notifications/project_notification_settings.dart';
import 'features/projects/notifications/project_notifications_providers.dart';
import 'features/plus/plus_bootstrap.dart';
import 'features/plus/plus_status.dart';
import 'features/plus/week_three_offer.dart';
import 'features/projects/projects_providers.dart';
import 'features/quotes/quotes_providers.dart';
import 'features/sync/sync_bootstrap.dart';
import 'features/sync/sync_providers.dart';
import 'features/widgets_bridge/widget_bridge_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Product analytics (docs/ANALYTICS.md): PostHog when the build has a
  // POSTHOG_API_KEY, a no-op otherwise. It sends nothing until the consent
  // rules allow it (AnalyticsBootstrap). Errors are chained to the existing
  // handlers first, so a crash during start-up is reported too.
  final analytics = createAnalytics();
  installAnalyticsErrorHandlers(analytics);
  await Hive.initFlutter();
  // The persistent sync queue records every local write of the
  // repositories (see docs in README "Sync").
  final queueStore = await HiveStringStore.open(SyncQueue.boxName);
  final metaStore = await HiveStringStore.open(SyncMeta.boxName);
  // One-time conversion of pre-rework projects data (targets → goals,
  // target time blocks → project time blocks), including the pending sync
  // entries and the pull cursors. Must run before the queue loads.
  await migrateHiveProjectsStorage(syncQueue: queueStore, syncMeta: metaStore);
  // Phase 4: a goal's consistent actions become habits linked to the goal
  // (one-off, idempotent; it creates habits, so it follows the flag, which
  // is ON by default since Release A: see FeatureFlags.releaseA).
  if (FeatureFlags.current.goalHabits) {
    await migrateHiveGoalHabits(syncQueue: queueStore);
  }
  final queue = SyncQueue(queueStore);
  final meta = SyncMeta(metaStore);
  final repository = await HiveHabitRepository.open(recorder: queue);
  final gameRepository = await HiveGameRepository.open(recorder: queue);
  // Projects (docs/PROJECTS.md), synced like habits.
  final projectRepository = await HiveProjectRepository.open(recorder: queue);
  // Projects notification toggles (device-local, Settings screen).
  final projectNotificationSettings = ProjectNotificationSettingsStore(
    await HiveStringStore.open(ProjectNotificationSettingsStore.boxName),
  );
  // Focus timer work / break lengths and the active session's phase plan
  // (device-local, docs/FOCUS.md).
  final focusLocal = FocusLocalStore(
    await HiveStringStore.open(FocusLocalStore.boxName),
  );
  // Sessions the missed-block sheet was already offered for (device-local).
  final missedBlockPrompts = MissedBlockPromptStore(
    await HiveStringStore.open(MissedBlockPromptStore.boxName),
  );
  // The bad-day kit's prompts shown and fresh starts are synced plan
  // prompts records; the old device-only box is copied into them once
  // (idempotent) and read as a fallback until then.
  final badDayLegacy = await HiveStringStore.open(BadDayStore.boxName);
  final migrationService = ProjectService(projectRepository);
  try {
    await BadDayStore(migrationService, badDayLegacy).migrateLegacy();
  } on Object catch (e) {
    // Never block the start: the old keys stay the fallback, and it is
    // retried on the next launch (the marker is written last).
    developer.log('Bad-day kit migration failed: $e', name: 'BadDayStore');
  } finally {
    await migrationService.dispose();
  }
  // The onboarding wizard's draft and status (device-local).
  final onboardingStore = OnboardingStore(
    await HiveStringStore.open(OnboardingStore.boxName),
  );
  // The reminder check: setup time, week-2 re-check, delivery evidence
  // (device-local, docs/NOTIFICATIONS.md "Reminder check").
  final reminderCheckStore = ReminderCheckStore(
    await HiveStringStore.open(ReminderCheckStore.boxName),
  );
  // The notifications list and the ledger of scheduled notifications
  // (device-local, per account, docs/NOTIFICATIONS.md).
  final notificationInbox = NotificationInboxStore(
    await HiveStringStore.open(NotificationInboxStore.boxName),
  );
  // Today's quote and the saved quotes, for offline use.
  final quotesCache = QuotesCache(
    await HiveStringStore.open(QuotesCache.boxName),
  );
  // The analytics consent answer (device-local, never synced).
  final analyticsConsent = AnalyticsConsentStore(
    await HiveStringStore.open(AnalyticsConsentStore.boxName),
  );
  // Day passes (a Plus feature unlocked for a day by an opt-in rewarded ad;
  // device-local, behind FeatureFlags.rewardedAds).
  final dayPasses = DayPassStore(
    await HiveStringStore.open(DayPassStore.boxName),
  );
  // Perseveo Plus (docs/PLUS.md): the last known plan per account, so an
  // offline start keeps a subscriber on Plus, and whether the week-three
  // offer was shown (device-local, never synced).
  final plusCache = PlusStatusCache(
    await HiveStringStore.open(PlusStatusCache.boxName),
  );
  final weekThreeOffer = WeekThreeOfferStore(
    await HiveStringStore.open(WeekThreeOfferStore.boxName),
  );
  // Remote feature flags (paywall, rewardedAds; README "Feature flags"):
  // the last server answer for this account, so it applies on the first
  // frame without waiting for the network (device-local, never synced).
  final featureFlagsCache = FeatureFlagsCache(
    await HiveStringStore.open(FeatureFlagsCache.boxName),
  );

  runApp(
    ProviderScope(
      overrides: [
        habitRepositoryProvider.overrideWithValue(repository),
        gameRepositoryProvider.overrideWithValue(gameRepository),
        projectRepositoryProvider.overrideWithValue(projectRepository),
        syncQueueProvider.overrideWithValue(queue),
        syncMetaProvider.overrideWithValue(meta),
        quotesCacheProvider.overrideWithValue(quotesCache),
        missedBlockPromptStoreProvider.overrideWithValue(missedBlockPrompts),
        badDayLegacyStoreProvider.overrideWithValue(badDayLegacy),
        onboardingStoreProvider.overrideWithValue(onboardingStore),
        reminderCheckStoreProvider.overrideWithValue(reminderCheckStore),
        notificationInboxStoreProvider.overrideWithValue(notificationInbox),
        projectNotificationSettingsStoreProvider.overrideWithValue(
          projectNotificationSettings,
        ),
        focusLocalStoreProvider.overrideWithValue(focusLocal),
        analyticsProvider.overrideWithValue(analytics),
        analyticsConsentStoreProvider.overrideWithValue(analyticsConsent),
        dayPassStoreProvider.overrideWithValue(dayPasses),
        plusStatusCacheProvider.overrideWithValue(plusCache),
        weekThreeOfferStoreProvider.overrideWithValue(weekThreeOffer),
        featureFlagsCacheProvider.overrideWithValue(featureFlagsCache),
        // featureFlagsProvider merges the remote values of the controller
        // (cache first, then the `feature-flags` function).
        remoteFeatureFlagsProvider.overrideWith(
          (ref) => ref.watch(featureFlagsControllerProvider),
        ),
      ],
      // Home-screen widgets: snapshot writer + queued widget check-offs
      // (no-op on web; see docs/WIDGETS.md).
      // Remote feature flags: fetched at start, on resume and on user
      // changes; never blocks the start.
      child: const FeatureFlagsBootstrap(
        child: WidgetBridgeBootstrap(
          child: NotificationsBootstrap(
            child: SyncBootstrap(
              child: GoalHabitsBootstrap(
                // RevenueCat follows the signed-in account (docs/PLUS.md);
                // before the ads, so a subscriber's cached plan is known.
                child: PlusBootstrap(
                  // Analytics consent follows the ad consent (UMP) form.
                  child: AdsBootstrap(
                    child: AnalyticsBootstrap(child: HabitQuestApp()),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
