# Google Play: Data safety answers

Play Console → *Policy → App content → Data safety*. Based on the code at
local main d94aea2, Release A (see the privacy policy
[`confirm-pages/privacy.html`](../../confirm-pages/privacy.html), served at
<https://perseveo.csmf.ro/privacy>, also <https://csmf.ro/perseveo/privacy>). Release A has no purchases and no AI; the free version
still shows AdMob ads, so every AdMob row below stays. Perseveo Plus
(subscriptions through RevenueCat, docs/PLUS.md) adds *Purchase history*
once its first build ships.

The Google Mobile Ads SDK part follows Google's own guidance,
<https://developers.google.com/admob/android/privacy/play-data-disclosure>.
**Re-check that page when you fill the form**: Google updates it when the
SDK changes.

## Overview questions

| Question | Answer | Why |
|---|---|---|
| Does your app collect or share any of the required user data types? | **Yes** | Account data synced to Supabase; AdMob SDK; product analytics and crash reports (PostHog EU) |
| Is all of the user data collected by your app encrypted in transit? | **Yes** | Supabase Edge Functions over HTTPS only; the AdMob SDK and PostHog use HTTPS |
| Which account creation methods does your app support? | **Username and password**, **OAuth** (Sign in with Google, Sign in with Apple) | Login screen |
| Do you provide a way for users to request that their data is deleted? | **Yes** | Profile → Delete account (in-app), the web page below, plus email request |
| Delete account URL (required with account creation) | **`https://perseveo.csmf.ro/delete-account`** (live since 2026-12-07) | Play requires a **web** link where users can request deletion without reinstalling the app. The new page (`web-app/`) signs the user in with an email link, asks them to type DELETE and deletes the account and **all** its data (same `account-delete` function as the app), with the email fallback for "Hide My Email" addresses |
| Can users request that some data is deleted without deleting the account? | **Yes** (optional answer) | In the app: deleting a goal, habit or task deletes it (and a goal's setup answers) from the server too |
| Has your app been independently validated against a global security standard? | **No** | |

## Data types

"Collected" = sent off the device. "Shared" = transferred to a third party
(Supabase is our processor/service provider, so sending data to it is **not**
sharing). "Ephemeral" = No unless stated.

| Category → type | Collected | Shared | Optional? | Purposes | Source |
|---|---|---|---|---|---|
| Personal info → **Email address** | Yes | No | Required | App functionality, Account management | Sign-up / Google / Apple sign-in |
| Personal info → **Name** | Yes | No | Optional (email sign-up); provided by Google/Apple | App functionality, Account management | Display name on Profile |
| Personal info → **User IDs** | Yes | No | Required | App functionality, Account management | Supabase user id |
| App activity → **Other user-generated content** | Yes | No | Required | App functionality | Projects, goals (title, deadline, status), plan tasks, time blocks, habits (name, emoji, colour, schedule, reminder time, linked goal) synced to the account; **goal setup answers** (personal: kind of goal, chosen obstacles and helps, optional free-text note) from the guided setup (`goal_profiles`, deleted with the goal and the account). The free text is optional; the rest are fixed choices |
| App activity → **Other actions** | Yes | No | Required | App functionality | Check-ins, attended marks, **focus sessions** (block, day, start, planned end, pauses, work / break lengths, skipped breaks, end, finished/stopped; `focus_sessions`), **session overrides** (moved / done as 10 minutes / let go; `session_overrides`), **bad-day kit memory** (which lighter-plan / check-in / fresh-start suggestions were shown, the check-in answer, fresh-start days; `plan_prompts`, no free text), the internal game state (XP ledger, achievements; not shown in Release A), quote loves |
| App activity → **App interactions** | Yes | **Yes** (Google, ads) | Required (AdMob); **Optional** (PostHog: can be turned off in Settings, off until consent in the EEA/UK) | Advertising or marketing, Analytics, Fraud prevention/security (AdMob); **Analytics** (PostHog) | AdMob SDK: ad impressions/taps, app launches. **PostHog (EU, our processor, so not "shared")**: screens viewed and product events (sign-in, project/goal/habit created, focus started/finished, plan exported…), linked to the Supabase user id; no free text, no email (docs/ANALYTICS.md) |
| Location → **Approximate location** | Yes | **Yes** (Google, ads) | Required | Advertising or marketing, Analytics, Fraud prevention/security | AdMob SDK derives it from the IP address |
| App info and performance → **Diagnostics** | Yes | **Yes** (Google, ads) | Required | Analytics, Fraud prevention/security | AdMob SDK; PostHog (app version, platform, device model/OS with each event) |
| App info and performance → **Crash logs** | Yes | **Yes** (Google, ads) | Required (AdMob); Optional (PostHog) | Analytics | AdMob SDK (per Google's disclosure page); **PostHog error tracking** (Flutter/Dart errors and native crashes, linked to the user id) |
| Financial info → **Purchase history** | Yes | No | Required (only for subscribers) | App functionality | **Perseveo Plus** (docs/PLUS.md): RevenueCat (our processor, so not "shared") receives the Google Play subscription purchase tokens and keeps the subscription status, linked to the Supabase user id. No email, no name, no payment card data (Google Play handles payment). Only in builds with the `REVENUECAT_ANDROID_KEY` secret |
| Device or other IDs | Yes | **Yes** (Google, ads) | Required | Advertising or marketing, Analytics, Fraud prevention/security | Advertising ID / App set ID, AdMob SDK |

Notes:

- **Product analytics (PostHog EU)**: added with the analytics PR, active
  only in builds made with the `POSTHOG_API_KEY` secret. It is our
  processor (data in the EU, used only to improve the app), so the PostHog
  rows are *collected*, **not shared**, purpose **Analytics**, and
  **optional** (Settings → Privacy → "Share anonymous usage analytics"; off
  until the user agrees in the EEA/UK). Linked to the Supabase user id (the
  *User IDs* row above), never the email or name. **Update these answers in
  Play Console by hand when the first build with the key ships.**
- **Not collected**: precise location, contacts, photos/videos, audio, files,
  calendar, messages, health & fitness data (a planner; the app doesn't read
  health sensors or Health Connect, and the setup's "Health or fitness" kind
  of goal is a planning category, not health data), financial info other
  than purchase history (no card or bank data: Google Play takes the
  payment), web browsing, installed apps.
- **Perseveo Plus (RevenueCat)**: added with the Plus PR (#61), active only
  in builds made with the `REVENUECAT_ANDROID_KEY` secret. Before the first
  such build ships, add *Financial info → Purchase history* (collected, not
  shared, purpose App functionality) in Play Console. RevenueCat collects
  device identifiers only when set by hand (`manualOnly`; the app sets
  none) and never receives an email or a name.
- **Calendar** (checked for issue #60, 2026-12-16): no `READ_CALENDAR` /
  `WRITE_CALENDAR` permission and no calendar code; the Week tab and the
  `perseveo://calendar/...` widget links are the app's own plan view.
  *Calendar events* stays **not collected**. Calendar write (issue #62) is
  not built; re-check this form when it ships.
- **Reminders, the focus timer's "Block done" notification and widgets**
  stay on the device (local notifications, exact alarms on Android when
  allowed): no data type for them.
- **Export my plan** builds the files on the device and hands them to the
  system share sheet; the app sends nothing, so it is not "collected" or
  "shared".
- **The onboarding draft** (answers before the plan is created) stays on
  the device until the plan is written; then only the goal profile above
  syncs.
- **The daily quote** (`GET /quotes`) is the same for everyone; signed-out
  requests carry no user data. The quote card and widget are retired in
  Release A.
- **Backend not deployed yet**: the `focus_sessions`, `session_overrides`
  and `goal_profiles` tables and functions exist as code only until the
  Release A backend deploy. Declare them anyway: the app collects them
  locally and syncs them as soon as the backend is live.
- **Bad-day kit memory** (`plan_prompts`, synced since the bad-day kit sync
  change): fits under *Other actions* above (same answers: collected, not
  shared, required, app functionality), so the form does not change. Its
  backend deploys with the app release that contains it.
- **Passwords** are sent to Supabase Auth only to sign in; Play does not list
  passwords as a data type (they fall under account management).
- *Shared* for the AdMob rows: Google's guidance says ads data is shared with
  Google. If the current guidance page says otherwise, follow it.

## Do Not Disturb access (`ACCESS_NOTIFICATION_POLICY`)

Declared for the optional **"Silence my phone during focus"** (Settings ›
Focus timer, off by default). It is not a runtime permission: the user grants
"Do Not Disturb access" in the system list. With it the app turns Do Not
Disturb on while a focus session runs (an automatic rule "Perseveo focus" on
Android 15+, the interruption filter before) and back off at pause / finish /
the planned end, and lets its own focus notifications through.

* **Data safety:** nothing to declare. No data is read, collected or sent;
  the state (whether the current DND is ours, the previous filter, the end
  time) stays in the app's preferences on the device.
* **Permissions declaration form:** Play has no dedicated form for it today
  (it is not in the sensitive / restricted permissions list), so nothing to
  fill in. If review asks, the answer is: "Optional focus feature. When the
  user turns on 'Silence my phone during focus', the app enables Do Not
  Disturb for the length of the user's focus session and restores the
  previous state afterwards. The user grants access in system settings; the
  app never changes Do Not Disturb without it."
* **Listing:** mention it among the focus features (draft line in
  play-listing.md) so the access is expected.

## Advertising ID declaration

*App content → Advertising ID*: **Yes**, the app uses an advertising ID;
purpose **Advertising or marketing** (and Analytics if you ticked it above).
The merged manifest gets `com.google.android.gms.permission.AD_ID` from the
Google Mobile Ads SDK.

## Ads declaration

*App content → Ads*: **Yes, my app contains ads.** Free accounts see
AdMob banners (between the habits on the Today tab, on a habit's detail
screen, under the Week grid, under a goal's plan and on the summary after a
focus session). In Release A every account is free, so everyone sees them.
