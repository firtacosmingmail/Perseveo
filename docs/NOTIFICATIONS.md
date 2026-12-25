# Notifications: reminder check (issue #57)

The scheduling itself (habit reminders, Projects notifications, ids, taps)
is described in the README ("Notifications per platform", "Projects
notifications") and `lib/features/notifications/README.md`. This page covers
the **reminder check**: making sure reminders really arrive, on day one and
in week two.

Code: `lib/features/notifications/reminder_check/`.

## Reminder check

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
