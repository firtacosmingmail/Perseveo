/// Where an ad slot sits (free accounts only: `entitlements.showAds` AND
/// `ADS_ENABLED`, see `adsVisibleProvider`). Ads are only ever placed on
/// these screens, one slot each (the habits list may repeat inline):
///
/// * [habitsList]: inline between habit cards on Today;
/// * [habitDetails]: under a habit's monthly calendar;
/// * [weekView]: under the Week grid (Week tab, Week view only);
/// * [goalDetails]: under a goal's plan (saved goals only);
/// * [focusDone]: on the calm "Block done" summary after a focus session
///   finished, never while a session runs or is paused.
///
/// NEVER on sign-in, profile, splash, edit or create screens, the wizards
/// (`/welcome`, the new-goal wizard), the focus timer while it runs, the
/// Today "What to do now" card, the plans-change sheet, the Projects list,
/// or at app open; no interstitials. Each slot keeps [adGapAbove] of empty
/// space from the nearest frequently tapped control (AdMob's
/// accidental-click policy).
///
/// Rewarded ads are not a placement: they are opt-in only (the user taps to
/// watch one), see `AdService.showRewarded` and `rewarded_day_pass.dart`.
enum AdPlacement {
  /// Inline in the Today tab's habit list, between habit cards (the unit
  /// keeps its old "habits list" name and AdMob ids). All habits has none.
  habitsList,

  /// On the habit details screen, under the monthly calendar.
  habitDetails,

  /// One adaptive banner under the Week calendar grid, outside it: never
  /// inside the grid, next to the Earlier / Later strips or day headers.
  weekView,

  /// On a goal's screen, under its plan (mirrors [habitDetails]).
  goalDetails,

  /// On the "Block done" summary shown when a focus session finishes,
  /// below its "Back to Today" button.
  focusDone,
}

/// Extra empty space (logical pixels) kept above the ad frame of
/// [placement], so it never sits right next to a frequently tapped button:
/// the Week "Later" strip, a plan task's tick / remove buttons, the Block
/// done "Back to Today" button.
double adGapAbove(AdPlacement placement) => switch (placement) {
  AdPlacement.habitsList || AdPlacement.habitDetails => 0,
  AdPlacement.weekView => 16,
  AdPlacement.goalDetails => 16,
  AdPlacement.focusDone => 40,
};

/// Number of habit cards before the first inline ad in the Habits list.
const habitsListFirstAdAfter = 3;

/// Number of habit cards between later inline ads.
const habitsListAdEvery = 6;

/// Whether an inline ad follows the [position]-th habit card (1-based) in a
/// Habits list of [total] cards: after card 3, then after every 6 more
/// (9, 15, ...); with fewer than 3 cards, one ad after the last card; none
/// for an empty list. Ads always sit between whole cards, so never between
/// a card and its check-in button.
bool habitsListAdAfter(int position, int total) {
  if (total <= 0 || position < 1 || position > total) return false;
  if (total < habitsListFirstAdAfter) return position == total;
  return position >= habitsListFirstAdAfter &&
      (position - habitsListFirstAdAfter) % habitsListAdEvery == 0;
}
