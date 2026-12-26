# Product analytics (PostHog)

The Flutter app (iOS, Android, web) sends product analytics to **PostHog EU
cloud** (`https://eu.i.posthog.com`, data stored in the EU). We track screen
views, a short list of product events, and errors/crashes. There is **no
session replay, no tap autocapture, no feature flags and no surveys**.

The website (`web-app/`) has its own setup; see `web-app/README.md`.

## Rules

- Event names are `snake_case`; every event has a small, fixed set of
  properties.
- Never send free text, titles or labels the user typed (project names, goal
  titles, habit names, notes), never an email and never a name.
- The user is identified by the **Supabase user id only**
  (`identify(<uuid>)` on sign-in and when a saved session is restored).
  `reset()` on sign-out, session expiry and account deletion.
- Person profiles: `identified_only` (anonymous users get no profile).
- Super properties (on every event): `app_version` (the build name, e.g.
  `1.0.3`) and `platform` (`ios`, `android`, `web`).
- Screen names come from route **templates** (`project`, never
  `/projects/<id>`). On web the page URL PostHog would add is removed for
  the same reason.

## Events

| Event | Properties | Sent when |
|---|---|---|
| `$screen` | `$screen_name`: one of `today`, `week`, `projects`, `project`, `goal`, `goal_new`, `habits`, `habit`, `habit_new`, `habit_edit`, `focus`, `profile`, `settings`, `reminder_check`, `welcome`, `plus`, `pomodoro`, `login`, `quotes`, `saved_quotes` | The router shows another screen (tab switches and pushed pages included; the same screen twice in a row counts once) |
| `sign_up` | `method`: `email` | An account is created (also when the email still needs confirming) |
| `sign_in` | `method`: `email` / `google` / `apple` | A sign-in succeeds (not the silent re-login after a password change). Google/Apple sign-ups count as `sign_in` (the server does not say whether the account is new) |
| `sign_out` | none | The user logs out (then `reset()`) |
| `onboarding_completed` | `time_blocks`: number | The onboarding wizard creates the plan |
| `project_created` | `source`: `onboarding` / `manual` | A project is created |
| `goal_created` | `source`: `onboarding` / `manual`; `plan_tasks`: number; `habits`: number | A goal is created (wizard, goal editor, onboarding) |
| `time_block_created` | `recurrence`: `weekly` / `monthly`; `days`: number of weekdays or month days; `minutes`: length | A time block is added from the block form (onboarding blocks are counted in `onboarding_completed`) |
| `habit_created` | `for_goal`: true/false | A habit is created (habit form, or habits added in the new-goal wizard) |
| `focus_started` | `planned_minutes`: number | A focus session starts on this device |
| `focus_finished` | `attended`: `yes` / `no`; `minutes`: focused minutes, rounded | A focus session finishes on this device |
| `focus_abandoned` | `minutes`: focused minutes, rounded | A focus session is stopped without finishing |
| `missed_block_choice` | `choice`: `move` / `shrink` / `let_go` | A choice on the "plans change" sheet succeeds |
| `plan_exported` | none | "Export my plan" succeeds |
| `reminder_test_passed` | `platform`: `android` / `ios` / `web` / `other`; `source`: `setup` / `settings` | "I got it" after the test reminder (setup wizard's last step, or Settings › Check that reminders arrive) |
| `reminder_test_failed` | `platform`; `source` | "It didn't arrive" (the fix guide opens; sent again after each "Send another test" that fails) |
| `reminder_test_skipped` | `platform`; `source` | "Skip this check", or "Not now" for reminders on the setup's last step |
| `reminder_recheck_warning_shown` | `platform`; `issue`: `notifications_off` / `not_scheduled` / `exact_alarms_off` / `battery_optimised` (the main one); `shows`: 1, or 2 when raised again after a dismissal | The week-2 reminder re-check raises its Today warning (docs/NOTIFICATIONS.md "Reminder check") |
| `account_deleted` | none | Sent (and flushed) right before the account is deleted, while the user is still identified; then `reset()` |
| `shrink_offered` | `source`: `after_skips` / `check_in` | The "make the plan lighter" sheet opens (bad-day kit, docs/PROJECTS.md "Bad-day kit"): `after_skips` on app open after two sessions in a row of a project did not happen (once per run), `check_in` from "Make it lighter" on the two-week check-in. No project id. |
| `shrink_accepted` | `kind`: `shorter` / `fewer` | The plan was made lighter from tomorrow: shorter sessions or fewer days. |
| `checkin_answered` | `choice`: `lighter` / `keep_going` | An answer on the two-week check-in (closing it without an answer sends nothing). No goal id, no quoted text. |
| `fresh_start_taken` | `boundary`: `monday` / `four_weeks_left` | "Start fresh" on the fresh-start offer. |
| `progress_view_opened` | `where`: `today` / `goal` / `widget_tap` | A goal's screen opens (its progress card: countdown, sessions done, hours bank; docs/PROJECTS.md "Progress toward the date"), once per opening of an existing goal: `today` from a goal's card in "Toward the date" on the Today tab, `widget_tap` from the Focus widget's countdown line (`perseveo://projects/<id>/goals/<id>`), `goal` any other way (Goals tab, project screen). Seeing the Today tab itself is the `$screen` `today`. No goal id or title. |
| `reminder_opened` | `platform`: `ios` / `android`; `kind`: `lead` / `start` / `deadline` / `plan_task` / `project_unknown` / `habit` / `test` / `block_done` / `phase`; `action`: `tap` / `start_focus`; `minutes_from_block_start`: number, rounded, negative before the start (only for `lead` / `start`, and only when the payload carries the start) | A notification is opened, by a plain tap or its "Start focus" action. This includes the tap that launched the app from a cold start (`getNotificationAppLaunchDetails`), which counts once per app run. Sent from the one tap handler (`NotificationTapHub` observer → `ReminderOpenedTracker`) whether or not the focus timer flag is on. `project_unknown` is a Projects reminder scheduled by an older version (`project:<id>`, could be a lead, deadline or plan task); an old three-part payload counts as `start` without minutes. A launch tap that arrives before consent is applied is held for up to 2 minutes: it is sent if sending turns on, and dropped if consent ends up off. No ids, titles or dates. |
| `notifications_list_opened` | `unread`: number (capped at 20); `total`: number (capped at 100) | The notifications list (`/notifications`) is opened from the Today bell (docs/NOTIFICATIONS.md "Notifications list"). Counts only: no titles, payloads, ids or dates. Tapping the single "While you were away" banner counts as `reminder_opened` (`action` `tap`), like tapping the notification; tapping a row in the list sends nothing extra. |
| `paywall_shown` | `source`: `settings` / `project_limit` / `week_three` / `link` | The Perseveo Plus screen (`/plus`, docs/PLUS.md) opens: from Settings › Perseveo Plus, from the free plan's second-project block, from the one-time week-three offer, or from `perseveo://plus` / any other link (e.g. a locked widget). |
| `purchase_started` | `package`: `monthly` / `annual` | The store's purchase sheet is opened for that package. No price, currency or product id. |
| `purchase_completed` | `package`; `trial`: `yes` / `no` | The purchase went through (`trial` yes when it started the free trial). |
| `purchase_cancelled` | `package` | The user closed the store sheet. |
| `purchase_failed` | `package`; `code`: a fixed snake_case RevenueCat / store error code (e.g. `network_error`, `store_problem_error`, `payment_pending_error`, `not_available`) | The purchase failed. Never the error message. |
| `restore_completed` | `plus`: `yes` / `no` | "Restore purchases" finished (`plus` yes when Plus is active afterwards). A failed restore sends nothing. |
| `widget_locked_tap` | `widget`: `today_habits` / `work_split` / `focus` / `pomodoro` | A locked home-screen widget (docs/WIDGETS.md "Plus gate") was tapped: its link `perseveo://plus?widget=<kind>` opened `/plus`. Sent by the app when the Plus screen opens from that link, right before `paywall_shown {source: link}`. Unknown kinds send nothing. |
| `pomodoro_widget_started` | `minutes`: the Pomodoro's length | Start was pressed on the Pomodoro widget. **Recorded by the widget** in the shared storage (`hq_widget_events_v1`) and sent by the app on its next start or resume, so the event time is the send time, not the tap time. |
| `pomodoro_widget_finished` | none | A Pomodoro started on the widget ran to its end (not when stopped early). Recorded by the Android end alarm, or by a native Stop / Reset / new Start over a done timer, and sent on the next app start or resume; or sent directly by the app when it notices a done, uncounted timer (next start / resume, the in-app view reaching 0, the in-app Reset). Counted once per timer (`finishedRecorded`). |
| `$exception` | PostHog's exception properties; `fatal`: `yes` / `no` | An uncaught Flutter/Dart error, or a native crash (Android exceptions, iOS signals; sent on the next launch) |
| `Application Opened` / `Application Backgrounded` / `Application Installed` / `Application Updated` | PostHog's defaults | App lifecycle (iOS/Android SDKs) |

Focus sessions that arrive from another device (sync) are not counted again.

**Widget events: what is feasible.** A home-screen widget has no PostHog
SDK and no consent state, and on iOS no code runs when a timer ends (only
the scheduled notification). So the widgets never send anything: the
Pomodoro widget appends `{type, minutes, at}` to a small list in the shared
widget storage (at most 50 kept), and the app sends it through the normal
`Analytics` interface (so the consent gate applies) when it next starts or
resumes (`drainWidgetEvents`, `lib/features/pomodoro/widget_events.dart`),
then clears it. The events carry the send time, not the tap time; a user
who never opens the app again sends nothing. A locked widget's tap opens
the app, so `widget_locked_tap` is sent at once.

Plus events never carry a price, a currency, a product or transaction id, or
any text: the subscription itself is known to RevenueCat (docs/PLUS.md), not
to PostHog.

### Insight: reminders opened at block start, by phone type (#57)

Ticket #57's success goal is answered by one PostHog **Trends** insight,
"Reminders opened at block start by phone":

- Series: `reminder_opened`, total count, filtered on `kind` = `start`
  (add a second series with `kind` = `lead` to compare with the 15-minute
  lead reminder).
- Breakdown: `platform` (`ios` / `android`).
- Optional filter: `minutes_from_block_start` between -15 and 10, to count
  only opens around the start; the `action` breakdown shows how many went
  straight to **Start focus**.
- The insight counts opens, not delivered reminders: the app does not
  report how many reminders were shown, so this is a count, not a rate.

Opens counted as `project_unknown` come from reminders that older app
versions scheduled before the update. They stop once every phone has
re-planned, which happens on the next app open.

## Consent

Analytics follows the existing ad consent (Google UMP, `lib/features/ads/`):

| Where | Default | How it changes |
|---|---|---|
| EEA/UK (UMP: consent required) | **Off** | A short prompt ("Help improve Perseveo?" Allow / No thanks) is shown **once, right after the UMP form** (and ATT on iOS). Nothing is sent, and the SDK is not even started, before "Allow" |
| UMP could not tell (offline first launch) or no UMP ran (web, ads off for the account, `ADS_ENABLED=false`) | **Off** | The same one-time prompt |
| Everywhere else (UMP: consent not required) | **On** | Settings switch |

**Settings → Privacy → "Share anonymous usage analytics"** turns it on or off
at any time (PostHog `optIn()` / `optOut()`); the choice is stored on the
device (hive box `analytics_consent`, never synced) and always wins over the
default. Off = no events, no screen views, no errors and no `identify`.

Why a separate prompt rather than the UMP purposes: the UMP form is Google's
IAB TCF message for the AdMob ad partners. PostHog is not one of its vendors,
and its purposes (ad storage, ad personalisation, measurement for ads) do not
map cleanly to product analytics, so reading them would be guesswork. A
plain question of our own, asked right after the UMP form, is clear for the
user and easy to audit. UMP's only role is to tell us whether the user is in
a region where consent is required.

## How it works (code)

- `lib/core/config/env.dart`: `posthogApiKey` (`--dart-define=POSTHOG_API_KEY`)
  and `posthogHost` (EU).
- `lib/core/analytics/`: `Analytics` (interface), `NoopAnalytics` (no key:
  tests, local runs), `SdkAnalytics` (the consent gate over an
  `AnalyticsBackend`), `PostHogBackend` (posthog_flutter, configured in
  code), `FakeAnalytics` (tests), `analyticsProvider`, the event helpers
  (`analytics_events.dart`), the GoRouter screen observer and the chained
  error handlers.
- `lib/features/analytics/`: the consent controller and store, the prompt and
  the Settings section, `AnalyticsBootstrap` (wraps the app in `main.dart`,
  inside `AdsBootstrap`) and the focus-event listener.
- Native auto-init is disabled (`com.posthog.posthog.AUTO_INIT` = false in
  `AndroidManifest.xml` and `Info.plist`), so PostHog starts only from Dart,
  after consent.
- **Web**: posthog_flutter drives a posthog-js instance. Instead of the usual
  snippet in `web/index.html` (which would load before consent and need the
  key in the repo), `posthog_web_loader_web.dart` loads posthog-js from
  `eu-assets.i.posthog.com` only after consent, with autocapture, page
  views, session recording, surveys and feature flags off.
- Errors: `FlutterError.onError` and `PlatformDispatcher.instance.onError`
  report to `Analytics.captureException` and then call the previous handlers.
  The SDK's own Dart autocapture stays off so nothing is sent twice; native
  crash capture is on.

## Run locally

Without a key nothing is sent (the no-op service), so plain `flutter run`
and `flutter test` are always safe. To send events to the PostHog project:

```sh
flutter run --dart-define=POSTHOG_API_KEY=phc_your_project_key
```

The key is the project API key from PostHog → Project settings (a public,
write-only token, but keep it out of the repo). Events show up in PostHog →
Activity within a minute (the SDK flushes every 30 s or 20 events). In the
EEA you first get the prompt; outside it analytics is on at once. To see the
prompt again, clear the app's data.

To test the EEA flow from elsewhere, use the UMP debug geography
(docs/ADMOB_CONSENT.md, debug builds only): `--dart-define=ADS_CONSENT_DEBUG_GEOGRAPHY=eea`,
`--dart-define=ADS_CONSENT_TEST_DEVICE_ID=<hashed id>` and
`--dart-define=ADS_CONSENT_RESET=true`.

## Release builds

The release CI passes the GitHub secret `POSTHOG_API_KEY` to both
`flutter build appbundle` and `flutter build ipa`
(`.github/workflows/release.yml`). If the secret is not set, the value is
empty and the build ships the no-op service: the release still builds.

## Store privacy answers

Adding analytics changes the store declarations (see
`docs/store/play-data-safety.md` and `docs/store/app-store-privacy.md`):
app interactions / product interaction, crash logs / crash data and other
diagnostics, linked to the user id, not used for tracking or ads. These must
be updated by hand in Play Console (Data safety) and App Store Connect (App
Privacy) when the first build with a key ships.
