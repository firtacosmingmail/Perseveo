# Notifications: missed notifications, the list, the reminder check

The scheduling itself (habit reminders, Projects notifications, ids, taps)
is described in the README ("Notifications per platform", "Projects
notifications") and `lib/features/notifications/README.md`. This page covers
**missed notifications** and the **notifications list**, then the
**reminder check**: making sure reminders really arrive, on day one and in
week two.

## Missed notifications

Code: `lib/features/notifications/inbox/`.

### Why they used to come in a burst

Every notification was handed to the OS as a separate alarm
(`flutter_local_notifications` `zonedSchedule`; on Android an `AlarmManager`
alarm per notification, `inexactAllowWhileIdle` unless "Alarms & reminders"
is allowed). When the phone holds those alarms back (Doze, App Standby
buckets, Samsung's sleeping apps, an app update or a reboot), Android posts
every overdue one **the moment the app wakes up**: the plugin's
`ScheduledNotificationReceiver` shows each alarm it receives with no check
of how late it is, and its boot / app-update receiver re-arms every cached
one-shot at its original (now past) time, which fires at once. The app then
re-planned on open and resume without remembering what had fired, and
nothing stopped a fire time at or before "now" from reaching the OS (the
habit and Projects planners filter, the focus "Block done" did not), which
also fires at once on Android and iOS. Result: on open, every missed
notification popped up one after the other.

### What happens now

* **Never a past fire time.** Every feature schedules through
  `RecordingNotificationScheduler` (`notificationSchedulerProvider`): a
  one-shot whose time has passed is dropped, a daily / weekly repeat moves
  to its next occurrence (`futureRequests`, compared to the second).
* **A ledger.** The same wrapper records what it scheduled (device-local
  Hive box `notification_inbox`, `s|<id>`). A cancelled or replaced
  notification whose time had come is moved into the list first, so a
  re-plan never loses it.
* **On app open and resume, before any re-plan** (`NotificationInbox.reconcile`,
  from `NotificationsBootstrap`): every ledger entry whose time came while
  the app was away goes into the list. The one-shots among them are
  cancelled at the OS, which removes them from the notification shade and
  stops alarms the OS was still holding back. From those, **at most one**
  is offered again: the most recent one that is still relevant
  (`pickMissedBanner`), as a single calm "While you were away" banner
  (`MaterialBanner`, "Not now" / "Open"). None when the app was opened from
  a notification (that tap is listed as read instead). Going to the
  background runs the same step without a banner, so what fired while the
  app was open is listed but never offered again.
* The banner is shown by the tab shell **after** the missed-block ("plans
  change") sheets and the bad-day prompt have finished, so two things never
  appear at once. Its relevance is checked again at that moment.
* Tapping the banner does exactly what tapping the notification does: it
  goes through `NotificationTapHub` (same routing, "Start focus" rules and
  `reminder_opened` with `action` `tap`).

### Relevance rules ("the reason it was sent is still active")

One pure function per kind (`notification_rules.dart`):

| Kind | Still relevant while… | Otherwise |
|---|---|---|
| Time block lead (15 min before) / start | the session has not ended, and is not skipped, moved (the new time gets its own reminder), attended, or of an archived / deleted project or block | list only |
| Focus phase change | that focus session is still active | list only |
| Focus "Block done" | that focus session is still active, i.e. practically never: it fires when the session ends | list only |
| Goal deadline (3 days, 1 day, the day) | the deadline day is not over and a not-done goal of that project has that deadline | list only |
| Plan task delivery | its delivery date has not passed and the task (and its goal) is not done | list only |
| Habit reminder | it is still the day it fired, the habit exists, is not archived and is not checked in that day | list only |
| Test reminder, old `project:<id>` payloads | never | list only |

## Notifications list

`/notifications`, from the bell in the Today header (a dot while something
is unread; screen reader label "Notifications, N unread").

* Recent notifications, delivered and missed, newest first, grouped by day
  (Today, Yesterday, then the date). Each row: the kind icon in the project
  colour (Projects notifications), the title and message, the time.
* Rows whose reason is no longer active are muted with "No longer active";
  they are informational. A still-active row does what the notification
  does (a habit reminder opens Today).
* Opening the list marks everything read (rows unread at open keep a small
  dot while the screen is open). "Clear all" (with a confirmation) empties
  it; reminders keep arriving.
* Entries are recorded when a scheduled time passes (seen at app open /
  resume / background, or when a re-plan replaces it) and when a
  notification is tapped, so the list works even if the OS dropped the
  notification. Best effort: a daily habit reminder missed several days in
  a row is listed once (its latest day).
* Kept for 14 days, at most 100 entries. Stored locally (Hive box
  `notification_inbox`), never synced, per account: a sign-out or another
  account clears it (`bindOwner`), and so does account deletion
  (`LocalDataWiper`).
* Analytics: `notifications_list_opened` (`unread`, `total`, counts only);
  see docs/ANALYTICS.md.

Tests: `test/features/notifications/inbox/` (`notification_rules_test.dart`:
the rules per kind with a fake clock, never a past time, the single pick,
pruning; `notification_inbox_test.dart`: the ledger, reconcile, taps,
per-account; `notifications_ui_test.dart`: the bell and its dot, the list
(grouping, stale style, clear all, small phone / dark), the single banner
and how it waits for the missed-block sheet).

## Reminder check (issue #57)

Code: `lib/features/notifications/reminder_check/`.

### 1. The test in setup (onboarding wizard, last step)

In the mobile apps the "Two reminders per block" card on the wizard's last
step now ends with a test:

1. **Turn on reminders** asks for the permission, then at once sends a
   **test reminder** that fires 5 seconds later (`kReminderTestDelay`). It
   goes through the same `NotificationScheduler.schedule` path as the real
   reminders (same channel "Habit reminders", same exact / inexact alarm
   mode on Android), so it tests what matters. A refused permission still
   sends it: it will not arrive, which leads to the fix guide.
2. **Did it arrive?** — **I got it** / **It didn't arrive** / **Skip this
   check**.
3. **It didn't arrive** shows the platform's fix guide (below) and **Send
   another test**.

**"Start my plan" stays disabled until the user answers "I got it" or
"Skip this check"** (a short line under the card says so). **Not now** on
the reminders themselves counts as skipping the check (no reminders, so
nothing to test; `reminder_test_skipped` is sent). On the web (and desktop)
there is no test: the Projects scheduler is a no-op there
(`reminderCheckSupportedProvider`), so the wizard behaves as before.

The test reminder uses id `kReminderTestNotificationId` (-0x524D54, outside
the habit `[0, 2^30)` and Projects `[2^30, 2^31)` ranges and clear of the
focus ids), so neither controller ever cancels it, and payload
`reminder_test` (a tap just opens the app).

### 2. The same test from Settings

**Settings › Project notifications › Check that reminders arrive**
(`/profile/settings/reminders`, `ReminderCheckScreen`, mobile apps only):
the same test card (`ReminderTestCard`, `source: settings`) with the fix
guide always shown below it. For an existing user who never went through
the wizard, the first answered test (passed or failed) starts the week-2
re-check clock.

### 3. The fix guide (`ReminderFixGuide`)

Each step says what to check and, where the system allows a link, opens the
right screen. Android shows the state it can read (On / Off, Unrestricted /
Optimised), re-read when the app comes back from the system settings.

**iOS**

| Step | What it says | Link |
|---|---|---|
| Notifications for Perseveo | Allow, Lock Screen + Banners, Notification Delivery "Immediate Delivery" | the app's notification settings (`openAppNotificationSettings`) |
| Focus modes | Add Perseveo under Allowed Apps of each Focus (Do Not Disturb, Sleep, Work…). With "Silence my phone during focus" set up through Shortcuts (docs/FOCUS.md), allow Perseveo in that Focus too, so "Block done" still arrives | none (iOS has no public link to Focus) |
| Scheduled Summary | Take Perseveo out of the Scheduled Summary | none |

**Android**

| Step | What it says | Link |
|---|---|---|
| Notifications for Perseveo | Allow, keep "Habit reminders" on | the app's notification settings |
| Alarms & reminders (only where it applies) | Lets reminders arrive on the minute | the existing exact-alarm request (`ExactAlarmAccess`) |
| Battery | Battery use "Unrestricted" / "Not optimised"; on **Samsung** (`Build.MANUFACTURER`) also: Settings › Battery › Background usage limits, remove Perseveo from **Sleeping apps** and **Deep sleeping apps** | `ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS` (the list), falling back to the app's details |
| Do Not Disturb | Turn it off or allow Perseveo | `android.settings.ZEN_MODE_SETTINGS`, falling back to Sound settings |

The battery link opens the optimisation **list**, never the direct "ignore
battery optimisations" request: that one needs the
`REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` permission, which Google Play only
allows for a few app types. The Android side lives in `MainActivity.kt`
(MethodChannel `ro.csm.perseveo/reminder_settings`: `isIgnoringBatteryOptimizations`,
`manufacturer`, `openBatterySettings`, `openDndSettings`). iOS needs no
native code (flutter_local_notifications covers permission, delivered
notifications and the settings link).

### 4. The week-2 re-check

Once per device, from **day 10 after setup** (the wizard finished with
reminders allowed, or the first test from Settings), on the first app start
from then on, the app silently checks (`ReminderCheckNotifier.runIfDue`,
started by `NotificationsBootstrap` after the habit reminders and **before**
the Projects controller re-plans, so it sees what the system still had
waiting):

| Check | Issue | How |
|---|---|---|
| Notification permission | `notificationsOff` | Android `areNotificationsEnabled`, iOS `checkPermissions` |
| Planned Projects reminders still pending | `notScheduled` | the planner's ids vs `pendingIds()` (a force stop or deep sleep clears Android alarms) |
| Exact alarms (Android) | `exactAlarmsOff` | `canScheduleExactNotifications` |
| Battery optimisation (Android) | `batteryOptimised` | `PowerManager.isIgnoringBatteryOptimizations`, **only** when no reminder was seen delivered since setup (it is Android's default and harmless on most phones) |

**Delivery evidence** (`ReminderCheckStore.lastDeliveredAt`): on every app
start / resume the app counts the habit and Projects reminders still on
screen (`getActiveNotifications`: the Android status bar, the iOS
Notification Centre), and every tap on such a reminder
(`NotificationTapHub.observer`). A passed test counts too, but never as
evidence for the re-check itself (it must come after setup). The absence of
evidence alone never raises a warning (people swipe reminders away).

Pure rules in `reminder_recheck.dart` (`findReminderIssues`,
`RecheckState`), stored device-local in the hive box `reminder_check`
(never synced: delivery is a property of the phone):

- nothing found → **done**, never runs again;
- something found → **Today shows one warning** ("Reminders may not be
  reaching you", the main reason, **Fix it** → the check screen with "What
  we noticed", and a close button). While it is up, every start / resume
  re-checks, so a fix in the system settings hides it by itself
  (`notScheduled` stays until dismissed: the app re-plans the cleared
  reminders right after the check, so later checks cannot see it);
- dismissed → checked once more **3 days later**; shown a **second and
  last time** only if still broken; then done for good.

`reminder_recheck_warning_shown` is sent each time the warning is raised
(1st or 2nd time), never on every start.

## Analytics

`reminder_test_passed` / `reminder_test_failed` / `reminder_test_skipped`
(`platform`, `source`: `setup` / `settings`) and
`reminder_recheck_warning_shown` (`platform`, `issue`, `shows`); see
docs/ANALYTICS.md. The check screen is the `reminder_check` screen view.
No free text.

## Tests

- `test/features/notifications/reminder_check/reminder_recheck_test.dart`:
  the pure rules (issues, day 10, dismiss + 3 days, at most two shows,
  JSON).
- `reminder_check_notifier_test.dart`: the notifier with a fake clock, fake
  scheduler, fake probe and fake analytics (test reminder, answers, the
  re-check scenarios).
- `reminder_check_ui_test.dart`: the Today warning (shown, dismissed, Fix
  it, small phone light / dark), the Settings entry, the iOS guide.
- `test/features/onboarding/welcome_screen_test.dart` "reminder check on
  the last step": the gate (confirm, fail → guide → send again, skip, a
  refused permission, "Not now").
