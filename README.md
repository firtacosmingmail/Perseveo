# Perseveo 🌱⚔️

An app that helps you **finish one goal**, for **iOS, Android and web**. A
short guided setup turns a goal into a plan and a booked first week; the
app reminds you 15 minutes before each work block and at its start (with a
**Start focus** button), runs a focus timer on the block, and when a block
goes by without you, asks what would help instead of counting it as
failed. Habits can be linked to the goal they serve. It is
**offline-first**: everything lives on the device (hive_ce) and works
without a connection. You sign in with an account (email and password,
Google or Apple; backend: Supabase), and while online the app syncs your
data with that account in the background, so it survives a reinstall or a
new phone. See [Sync](#sync) and [Backend (Supabase)](#backend-supabase).

**Release A** (implementation plan phases 0–4 plus Export) is what main
builds today: its feature flags are on by default (see
[Feature flags](#feature-flags)); paid plans and AI are not built yet. The
free version (every account, for now) shows AdMob ads
([Advertising](#advertising-admob)). The game layer (XP, levels,
achievements) still runs underneath but is hidden.

## Features

Bottom bar: **Today**, **Week**, **Projects**. The person icon at the top of
Today opens Profile.

- **Guided setup** (`/welcome`, `lib/features/onboarding/`): seven short
  steps (what you want to finish, by when, what usually gets in the way,
  what would help, when you can work on it, your first steps, your first
  week). It ends with one project, one goal, three editable starter tasks
  and weekly time blocks that do not clash with anything else, writes them
  in one go, asks for notification permission (explaining the two
  reminders per block) and says what Pro will add later (no price, no
  payment). It opens by itself for an account that has never had a
  project, and "New project" offers it first ("Guided setup
  (recommended)"; "Just a name" is the other choice). The "what gets in the
  way / what would help" answers are stored as a goal profile (personal
  data). Details: [docs/PROJECTS.md](docs/PROJECTS.md#onboarding-phase-3-ff_onboarding).
- **Today tab** (`/today`, the home): a greeting, the sync indicator and
  the Profile button; the **quote of the day** (a quiet card; tap it for
  the Quotes screen, ♥ to save it; nothing shows when there is no quote,
  e.g. offline with nothing cached); the **next block** with its **Start
  focus** button on the day; **Toward the date**: for each active goal
  with a date ahead (at most 3, soonest first) its countdown ("37 days
  left"), "9 of 24 sessions done" with a thin bar and the hours so far
  (tap: the goal screen, whose top card adds the hours bank "31 hours toward
  Exam"; [docs/PROJECTS.md](docs/PROJECTS.md#progress-toward-the-date-issue-58)); the plan **tasks due** today (and overdue
  ones) of the active goals; and today's **habits** of the active goals,
  grouped by goal with "Not linked to a goal" last, with big check-in
  buttons and a done count. The **+** next to the Habits title opens the
  new-habit form; "All habits" opens the full list (`/habits`: today's,
  other and archived habits).
- **Focus timer** (`/focus`, `/focus/start?block=&date=`): runs on one
  session of a time block; pause, resume, finish early or stop. It is
  stored as timestamps, so it survives the app being killed, and a
  "Block done" notification fires at the planned end. Focusing for at least
  half the block and at least 10 minutes marks the session attended (elapsed
  session time minus pauses, **breaks included**).
  Contract: [docs/FOCUS.md](docs/FOCUS.md).
  **Work and breaks (pomodoro):** the block runs as cycles of work then
  break (default **50 / 10**, set in Settings › Focus timer: work 10–120
  min, break 0–30 min, break 0 = one plain timer), the last phase cut at
  the block end. `/focus` shows the phase (Work / Break), its countdown,
  the cycle ("Cycle 2 of 3") and the time left in the block, with **Skip
  break** during a break; "Break time — 10 min" / "Back to work"
  notifications fire at each phase change, and the Focus widget counts
  down the current phase. The lengths are set per device and captured
  into the session when it starts (a change mid-session does not shift
  it); the session's plan (`workMinutes`, `breakMinutes`,
  `skippedBreaks`) **syncs**, so another device shows the same phases and
  a Skip break on one device moves them on the others. Sessions from
  before the plan synced fall back to the device-local plan; older app
  builds keep syncing (they see a plain timer). Phases are derived from
  the session's timestamps, never a counter.
  **Silence my phone during focus** (Settings › Focus timer, off by
  default, per device): on **Android** the app turns Do Not Disturb on
  while a session runs and off at a pause, finish, stop or the planned end
  (an `AutomaticZenRule` "Perseveo focus" on Android 15+, the interruption
  filter before, never over a DND the user set; needs the Do Not Disturb
  access, `ACCESS_NOTIFICATION_POLICY`; the end is a native alarm, so it
  works with the app killed; Perseveo's focus alerts use the `focus_timer`
  channel, allowed through). On **iOS** apps cannot change Focus: the
  **Start focus** / **End focus** App Intents (Shortcuts, iOS 16+) and an
  in-app "Set up with Shortcuts" guide let the user chain them with "Set
  Focus". Hidden on the web. Details: [docs/FOCUS.md](docs/FOCUS.md#silence-my-phone-2026-12-09).
- **Plans change** (the missed-block sheet): when a block's session ended
  with no attended mark and no focus session, the next app open shows "Plans
  change. What would help with this block now?" with **Move it** (up to
  three free slots this week), **Do 10 minutes now** (a 10-minute focus
  session) and **Let it go**. No "missed", "failed" or streak wording, and
  no notification for it. Also reachable from the session sheet on the
  Week tab. Rules: [docs/PROJECTS.md](docs/PROJECTS.md#missed-blocks-ff_missed_block).
- **Bad-day kit** (issue #59, same flag): after two sessions in a row of a
  project did not happen (let go or slipped by), the next app open offers
  once per run to **make the plan lighter** (shorter sessions, e.g.
  45 → 30 min, or fewer days) instead of more reminders; it changes the
  blocks from tomorrow only, so past sessions and attended marks stay, and
  the "N of M sessions done" line is recalculated. 10–14 days after a goal
  was created, a **check-in** ("Two weeks in. Want to make this lighter or
  keep going?") quotes the user's own setup answers. On a Monday (to
  Wednesday) or with four weeks left before a goal's date, a **fresh start**
  tucks away the earlier sessions that did not happen (UI only, nothing is
  deleted). At most one of them per app open, each shown once per account:
  the memory (prompts shown, the check-in answer, fresh starts) **syncs**,
  so a prompt seen on one phone is not shown on another and a fresh start
  hides the same sessions everywhere. Rules: [docs/PROJECTS.md](docs/PROJECTS.md#bad-day-kit-issue-59).
- **Habits linked to goals**: a habit can serve a goal (the habit form's
  "Goal" picker, "Habits for this goal" in the goal editor and the new-goal
  wizard). Finishing or deleting a goal archives its habits. Older goals'
  consistent actions were converted to linked habits once
  ([docs/PROJECTS.md](docs/PROJECTS.md#habits-for-a-goal-phase-4-ff_goal_habits)).
- **Export my plan** (Settings → Your data): a versioned JSON file and a
  readable Markdown copy of the whole plan, built on the device and handed
  to the share sheet (downloaded on web). Nothing goes to the server.
  Format: [docs/EXPORT.md](docs/EXPORT.md).
- **Create / edit a habit** (`/habits/new`, `/habits/:id/edit`): name, emoji,
  colour, schedule, start date and an optional reminder time, with a live
  preview card. Editing also lets you archive or delete the habit.
- **Habit details** (`/habits/:id`): current and best streak, total
  check-ins, completion rate, a monthly heatmap where you can check in or undo
  today and past days, and edit/archive/delete actions.
- **Week tab** (`/week`; the old `/calendar` redirects here): a **Week |
  Month** toggle at the top, **Week** (the work split) by default.
  - **Month**: a month grid with a progress ring per day and a ⭐ marker
    for Perfect Days. Days on which a plan task is due to be delivered get a
    small 📦 marker under the number (a green tick once every task of that
    day is done). Tap a day to see the habits due that day and check them in
    (today and past days; future days are read-only), followed by the plan
    tasks due that day ("Tasks due"), which you can check off on any day;
    tapping a task opens its goal. Swipe or use the arrows to change month,
    and "Today" to jump back.
  - **Week** (work split): a Monday-first week with hour rows and a block for
    every session of every (non-archived) project's time blocks, coloured
    per project and labelled with the block's label, or the project name
    when it has none (✓ when attended). Swipe or use the arrows to change
    the week, and "Today" to jump back. Goal deadlines show as 🚩 flags in
    the day headers (tap for the names). Tapping a block opens a sheet with
    the label, project and times, a button to mark the session attended
    (today and past sessions only), "Open project" and, for a session that
    went by unattended, "Plans changed? Move it or let it go". Moved
    sessions show at their new time. Open-ended blocks
    (no end date) repeat every week for good. On wide screens
    (tablets, web) the week grows up to 1100 px wide; on small phones the
    labels shrink to fit. The hours **fit the available height** (no
    vertical scroll): 06:00–20:00 by default, extended automatically per
    week to cover any session outside it (floor of the earliest start,
    ceiling of the latest end; never smaller than 06–20). "Earlier" /
    "Later" buttons above and below the grid reveal 2 more hours per tap
    (down to 00:00 / up to 24:00) at the **same row height**: the grid
    (and the project details card) grows taller instead of squeezing the
    rows, and the Week tab's work split then scrolls vertically as a
    whole (the grid has no scroll of its own; "Later" scrolls the new hours
    into view). "Reset" shrinks it back to the fitted height; a manual
    expansion is kept while you stay on the week and reset when the week
    changes. Range and height changes animate. Rows are at least 12 px
    (below 16 px only every second hour is labelled); if the automatic
    range cannot fit at 12 px, the grid is taller than the frame and
    scrolls with the page.
  The same week view (`WorkSplitView`, in
  `lib/features/projects/ui/work_split_view.dart`) is reused on the project
  details, filtered to that project.
- **Projects tab** (`/projects`; labelled "Goals" before): your projects, each card listing its
  goals with a status chip and plan progress (tasks done/total). Create a
  project with the "New project" button (guided setup or just a name);
  rename, archive or delete it from
  the card's ⋮ menu. Archived projects sit in an "Archived" section; their
  time blocks still count, so they still block clashing times.
- **Project details** (`/projects/:id`): the project's **goals** with
  deadline ("Due in 5 days" / "2 days overdue"), a status chip you tap to
  change, and plan progress. The progress is for display only: **you set the
  status yourself**, and the app never changes it. Then the project's **time
  blocks** (label, days, times, "ongoing" or the end date) with add, edit
  (tap) and delete; the **upcoming sessions** (today's first, with **Start
  focus** and the check button to mark them attended; later ones can be
  marked on the day), the past week's sessions (to add a mark afterwards),
  and the work split card (the Week tab's week view filtered to this
  project, archived or not).
- **Time blocks** belong to the project: an optional label (e.g.
  "Editing"), a start and end time, days of the week **or** days of the
  month, an optional start date and an optional end date (none = ongoing).
- **New goal wizard** (`/projects/:id/goals/new`): four steps with a 1/4 …
  4/4 indicator, Back and Next (disabled until the step is valid):
  1. the goal's title (required; goals have no description field),
  2. the deadline (required; date picker or "in 1 week / 1 month / 3
     months"),
  3. the plan tasks (optional, "Skip"),
  4. **Habits for this goal** (optional; habit drafts made with the habit
     form, created with the goal). With `FF_GOAL_HABITS=false` this step is
     the old consistent actions list.
  Back keeps what was entered; closing with something entered asks to
  discard it. Nothing is saved until **Create goal**, which writes the goal
  (status Not started), its tasks and its habits in one go
  and opens the goal's screen.
- **Goal editor** (`/projects/:id/goals/:gid`): title, deadline and status
  (not started / in progress / done). You also edit its **plan** (add, edit and remove tasks, each with
  an optional delivery date, and check them off) and its **Habits for this
  goal** ("Add a habit" opens the habit form with the goal set). With
  `FF_GOAL_HABITS=false` the section is the old **consistent actions**
  text list (no times, no tick-off, no XP).
- **No overlapping time blocks**: the time block form shows live which blocks
  it clashes with, across all projects including archived ones. Saving a
  clashing block is **blocked**: the message names the clashing project,
  its block label and times, and the form stays open. Goals never clash
  (they have no times). Data model and rules:
  [docs/PROJECTS.md](docs/PROJECTS.md).
- **Game layer (hidden)**: the Quest tab, level chip, XP floats, confetti
  and achievement toasts were removed in Release A. The game engine still
  runs and syncs (XP ledger, achievements; see [Game rules](#game-rules)),
  so the layer can come back without losing history. Old `/quest` links
  open Today. Only the mascot remains, on the splash and login screens.
- **Quotes**: the quote of the day is back on Today (a calm card, see
  above). The signed-out quote screen and the Daily quote widget stay
  retired. **Saved quotes** (`/quotes/saved`, Profile → Inspiration) lists
  the quotes you loved, and the Quotes screen (`/quotes`) opens from the
  Today card. Old `/quote` and `perseveo://quotes` links open Today. See
  [Quotes](#quotes).
- **Profile** (`/profile`, the person icon at the top of Today): your
  name, email, member-since date and sign-in method; Saved quotes; Settings
  (the "Notifications" row); change your password, log out or delete your
  account. See [Profile & account](#profile--account).
- **Reminders**: notifications at each habit's reminder time, following its
  schedule, with rotating messages.
- **Projects notifications**: 15 minutes before each time block session
  and at its start (with **Start focus**), "Block done" when a focus
  session ends, as a goal's deadline approaches, and the day before a plan
  task is due. Each type can be switched off in **Settings** (Profile →
  Notifications). See [Projects notifications](#projects-notifications).
- **Home-screen widgets** (iOS and Android): Today's habits, Work split
  and **Focus** (the running timer's countdown, or the next block). See
  [Home-screen widgets](#home-screen-widgets).
- **Offline-first sync**: everything works offline; when signed in and
  online, habits, check-ins, the game state and the Projects records
  (including focus sessions, session overrides, goal profiles and the
  bad-day kit's plan prompts) sync
  with your account in the background (the ☁️ indicator in the Today
  header; tap it to sync now). See [Sync](#sync).
- **Light and dark mode** follow the system setting (the status bar
  follows too). Bright palette, rounded shapes, Fredoka headings and Nunito
  body text.

Checking in works the same way on every screen (Today, All habits,
Details, Week › Month, the widget). Each one calls
`HabitService.toggleCompletion`, so streaks, the (hidden) XP and calendar
markers stay in sync whichever screen you use.

## Recurrence types

| Type | Due on | Streak counted in |
|---|---|---|
| **Daily** | every day | days |
| **Specific weekdays** | the chosen weekdays (e.g. Mon/Wed/Fri) | scheduled days |
| **Every N days** | the start date, then every N days | scheduled days |
| **X times per week** | any day until the weekly target is met (ISO weeks, Mon–Sun) | weeks that hit the target |

Nothing is due before a habit's start date, and archived habits are never due.
Streaks only count scheduled periods. Missing a day the habit isn't scheduled
on never breaks a streak. Today (or the current week) adds to the streak once
it's done, but can't break the streak before it is over.

## Game rules

> **Hidden in Release A.** No screen shows XP, levels, titles or
> achievements any more, and there are no celebrations. The engine below
> still runs and syncs, so nothing is lost if the layer comes back
> ([lib/features/game/README.md](lib/features/game/README.md)).

**XP**
- **Check-in**: 10 XP, plus a **streak bonus** of +1 per streak day (or week),
  up to **+10**. A check-in that brings a streak to 4 earns 14 XP. From a
  10-day streak on, every check-in earns 20 XP. Check-ins on days the habit
  isn't scheduled get no bonus.
- **Perfect Day**: **+25 XP** when every habit due that day is done. This
  also counts for past days you complete later.

**Projects XP**
- **Plan task finished**: **10 XP** (the same as a check-in without a
  streak).
- **Session attended** (a session of a project time block, today or a past
  day only): **15 XP**. A session is a timed block of focused work, so it is
  worth a bit more than a plain check-in, but less than a check-in on a
  10-day streak (20 XP).
- **Goal set to done**: **50 XP**, a milestone worth two Perfect Days.

Undoing takes exactly that XP back, like un-checking a habit: un-checking a
task, un-attending a session or setting a goal back from done. Deleting a
plan task, goal, time block or project removes the XP its items held.
Archiving a project keeps its XP. Creating or editing projects, goals,
tasks, time blocks or consistent actions never grants XP (consistent
actions never earn XP).

*Balance*: a typical day with 3 habits on a streak (≈ 45–60 XP) plus a
Perfect Day (25) earns ≈ 70–85 XP; adding one attended work session and a
finished plan task (25 XP) is a ~30–35 % boost, and finishing a goal (50)
is a once-in-a-while spike, about level 1 → 2 halfway on its own.

**Levels**: going from level *n* to *n + 1* costs **100 × n XP** (level 1→2
costs 100, 2→3 costs 200, and so on). Level *L* starts at 50·L·(L−1) total XP.

| Levels | Title |
|---|---|
| 1–2 | Sprout |
| 3–4 | Seeker |
| 5–7 | Adventurer |
| 8–10 | Hero |
| 11–14 | Champion |
| 15–19 | Legend |
| 20+ | Mythic |

**Achievements (18)**

| Achievement | How to unlock it |
|---|---|
| A New Quest | create your first habit |
| First Step | your first check-in |
| Warming Up / On Fire / Unstoppable / Centurion | a 3 / 7 / 30 / 100 streak |
| Getting Started / Habit Builder / Triple Digits / Habit Master | 10 / 50 / 100 / 500 total check-ins |
| Perfect Day | your first Perfect Day |
| Juggler | 5 active habits at once |
| Checked Off ☑️ | finish your first plan task |
| In the Zone ⏱️ / Deep Worker 🧠 | 10 / 50 time block sessions attended |
| Bullseye 🎯 | set your first goal to done |
| Sharpshooter 🏹 | 5 goals done |
| Mission Complete 🏆 | a project with at least one goal and every goal done |

(The Quest tab that showed them is gone.)

*Review for missed days (issue #58, 2026-12-16).* The four streak badges
(Warming Up / On Fire / Unstoppable / Centurion) unlock on the best streak
**ever** (`GameState.bestStreakEver`) and are never revoked, so a missed day
takes nothing away, but they do reward a run of days that a missed day
resets, and so does the check-in **streak bonus** (+1…+10 XP, smaller after
a break). Every other achievement and every project grant is cumulative
(check-ins, sessions attended, tasks and goals done) and never resets.
Nothing was changed: the layer is hidden (no badge, XP or streak bonus is
shown), and changing amounts or retiring persisted ids would make synced
ledgers disagree between app versions. If the layer comes back, retire the
streak badges and the streak bonus first (in one release that recomputes
the ledger). The calm progress views (countdown, sessions done, hours bank)
replace them as the reason to come back.

The achievement ids
`first_target_done` and `targets_5` predate the goals rename and are kept, so
badges already earned stay earned.

**Anti-toggle-exploit**: every XP grant goes into a ledger, keyed by what
earned it (`habit + date` for a check-in, `date` for a Perfect Day,
`task:<id>`, `session:<timeBlockId>|<date>` and `target:<goalId>` for
projects; the `target:` prefix predates the goals rename and is kept so old
ledgers stay valid).
Un-checking a habit takes back exactly the XP that check-in earned, and the
Perfect Day bonus if that day is no longer perfect. Turning a check-in (or a
plan task, session or goal status) on and off any number of times
therefore nets 0 XP. Deleting a habit removes the XP
of all its check-ins. Level-up and achievement celebrations are shown only
once, ever. Creating, editing or archiving a habit never grants XP.

## Running the app

Requirements: Flutter 3.44+ (Dart 3.12+). For iOS you also need Xcode
(macOS only), but not CocoaPods; for Android, the Android SDK (Android Studio
or command-line tools).

```sh
flutter pub get

# Web (Chrome)
flutter run -d chrome
flutter build web                 # output in build/web

# Android (device or emulator)
flutter run -d android
flutter build apk --debug         # build/app/outputs/flutter-apk/app-debug.apk

# iOS (simulator or device; signing is needed for a device)
open -a Simulator && flutter run -d ios
flutter build ios --no-codesign

# Checks
flutter analyze
flutter test
```

`flutter devices` lists the available targets.

### iOS dependencies (Swift Package Manager)

iOS plugins are built with Swift Package Manager; there is no Podfile and
`pod` is never run. Flutter generates
`ios/Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage` from
`pubspec.lock` on every build, and both the `Runner` and `HabitQuestWidgets`
targets link it. Xcode fetches the native SDKs (Google Mobile Ads, UMP,
Google Sign-In and their dependencies) itself; their versions are pinned in
`ios/Runner.xcworkspace/xcshareddata/swiftpm/Package.resolved` (and the copy
under `Runner.xcodeproj/project.xcworkspace`), so commit those when they
change.

Every iOS plugin must ship a `Package.swift` (`ios/<plugin>/` or
`darwin/<plugin>/` in its pub package). If a new plugin does not, Flutter
prints "The following plugins do not support Swift Package Manager" and tries
to fall back to CocoaPods, which this project no longer has: pick a version
with SwiftPM support or another plugin.

If `flutter build ios` says "Application not configured for iOS" or a native
assets hook fails on `xcrun --show-sdk-path`, `xcode-select -p` points at
the Command Line Tools: run
`sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` (build
hooks do not see a `DEVELOPER_DIR` set only in the shell).

### Environment config

The app talks to the Supabase Edge Functions only (never to tables
directly). **The app works out of the box**: a plain `flutter run` (no
`--dart-define`) talks to the live backend.

**Where dev/prod live (the one file to edit):**
[`lib/core/config/env.dart`](lib/core/config/env.dart) has an `AppEnv`
enum (`dev`, `prod`) and the `appEnvs` map with each environment's
`supabaseUrl` and `supabaseAnonKey`. Both currently point at
`https://fwikodmrfoorbstmkedx.supabase.co`. To move prod to another project,
change the `AppEnv.prod` entry there.

**Picking an environment:** `prod` in release builds, `dev` otherwise
(debug/profile). Force one with `ENV`:

```sh
flutter run --dart-define=ENV=prod
flutter build web --dart-define=ENV=dev
```

**Overriding (other servers, local Supabase):** a non-empty
`SUPABASE_URL` and/or `SUPABASE_ANON_KEY` define replaces the chosen
environment's value, each one independently:

| Define | Default | Meaning |
|---|---|---|
| `ENV` | `prod` in release, else `dev` | Which `appEnvs` entry to use |
| `SUPABASE_URL` | the env entry's URL | Project URL; the app calls `{SUPABASE_URL}/functions/v1/<name>` |
| `SUPABASE_ANON_KEY` | the env entry's anon key | Public **anon** key, sent as `apikey` on every request |

```sh
flutter run --dart-define=SUPABASE_URL=http://127.0.0.1:54321 \
            --dart-define=SUPABASE_ANON_KEY=eyJhbGciOi...

# Or keep overrides in a file (env/*.json is gitignored)
cp env/example.json env/local.json     # then fill it in
flutter run --dart-define-from-file=env/local.json
```

`env/local.json` looks like:

```json
{
  "SUPABASE_URL": "https://fwikodmrfoorbstmkedx.supabase.co",
  "SUPABASE_ANON_KEY": "eyJhbGciOi..."
}
```

The login screen's "Server not configured" message only appears if the
resulting URL or key is empty, which does not happen with the built-in
entries.

**Keys:** the anon (publishable) key is public by design: it ships inside
every client, and row-level security plus the Edge Functions protect the
data. That is why it is committed in `env.dart`. The `service_role` (secret)
key bypasses all of that and must **never** be put in the app, in
`env.dart`, or in any define.

### Feature flags

Features merge into main behind compile-time flags in
[`lib/core/config/feature_flags.dart`](lib/core/config/feature_flags.dart),
one per implementation-plan phase. The **Release A** flags are **on by
default** (release and debug alike, `FeatureFlags.releaseA`); `ai` stays
**off** unless turned on, so half-built work never reaches users.
`paywall` and `rewardedAds` are **remote** flags (see *Remote flags* below):
off until the server turns them on, without a new build. Set a flag with
`--dart-define` (`true`, `1`, `yes` or `on`; `false`, `0`, `no` or `off`
turns a flag off):

| Define | Flag | Default | Feature |
|---|---|---|---|
| `FF_FOCUS_TIMER` | `focusTimer` | on | Focus timer, its reminders (15-minute lead, Start focus) and widget |
| `FF_MISSED_BLOCK` | `missedBlock` | on | The missed-block path ("Plans change" sheet) |
| `FF_ONBOARDING` | `onboarding` | on | The guided setup (`/welcome`) |
| `FF_GOAL_HABITS` | `goalHabits` | on | Habits linked to goals (docs/PROJECTS.md "Habits for a goal"; with it on, the app runs the one-off consistent actions → habits migration at start) |
| `FF_PAYWALL` | `paywall` | **remote** (off) | Perseveo Plus ([docs/PLUS.md](docs/PLUS.md)): the free plan's one-project limit and the Plus entry points. Only applies in builds with a RevenueCat key. Controlled by the server; the define only overrides it locally (the release CI never sets it) |
| `FF_AI` | `ai` | off | AI breakdown and review (not built; nothing reads it yet) |
| `FF_REWARDED_ADS` | `rewardedAds` | **remote** (off) | Opt-in rewarded ads that unlock a Plus feature for a day (see *Advertising* > *Rewarded ads and day passes*; no button uses it yet) |
| `FF_ALL` | all of the above | off | Every flag on (an explicit `FF_X=false` still wins) |

```sh
flutter run --dart-define=FF_FOCUS_TIMER=true
flutter run --dart-define=FF_ALL=true --dart-define=FF_PAYWALL=false
# or add them to your gitignored env/local.json:
#   { "FF_FOCUS_TIMER": "true" }
flutter run --dart-define-from-file=env/local.json
```

Code reads them through `featureFlagsProvider` (override it in tests, e.g.
`featureFlagsProvider.overrideWithValue(FeatureFlags.all)`), or
`FeatureFlags.current` where there is no `ref` (compile-time values only,
never the remote ones). Never turn `FF_AI` on in a release build until the
feature is finished.

#### Remote flags (`paywall`, `rewardedAds`)

These two are switched from the Supabase database, without a release
(#84), through the `feature-flags` Edge Function
([supabase/API.md](supabase/API.md) "Feature flags"). The other flags
(`focusTimer`, `missedBlock`, `onboarding`, `goalHabits`, `ai`) stay
compile-time: the server never changes them (`goalHabits` runs a one-off
migration at start). Web never fetches them (it can't sell Plus).

**Which value wins**, highest first:

1. An explicit `--dart-define` (`FF_PAYWALL`, `FF_REWARDED_ADS`, or
   `FF_ALL=true`), true **or** false. For local runs and tests only; the
   release CI never passes them (a define would defeat the server's off
   switch).
2. The last successful server answer for this account on this device
   (hive box `feature_flags_cache`; another account never sees it).
3. Off.

**How the server decides** (per flag, for the caller's platform row):
`the caller is a tester for that flag OR (enabled AND build >= min_build)`.
No row, an unknown platform or a missing build is off.

The app reads the cached value on the first frame (never waiting for the
network), then fetches at start, on every sign-in / sign-out / account
change, and on resume (at most every 5 minutes). Failures keep the cached
value silently. A new value applies live, with no restart.

**Session storage**: the session (access + refresh token) is kept with
`flutter_secure_storage`: Keychain on iOS, Keystore-backed encrypted
preferences on Android, and on web an encrypted value in `localStorage`
(WebCrypto, which needs `https://` or `localhost`). The access token is
refreshed about 60 s before it expires, and once on any `401` response.
Logging out (Profile) clears the stored session; the habits stored on the
device are kept (see [Sync](#sync) for what happens when another account
signs in).

##### How to change a flag

**Where.** In the Supabase dashboard of project `fwikodmrfoorbstmkedx`
(<https://supabase.com/dashboard/project/fwikodmrfoorbstmkedx>):

- **Table Editor** → table `feature_flags`: one row per flag and platform
  (`paywall` and `rewardedAds`, each for `ios` and `android`, so 4 rows).
  Click a cell to edit it, then save.
- **Table Editor** → table `feature_flag_testers`: the accounts that always
  get a flag.
- Or **SQL editor**, with the SQL below (or the rest of
  [docs/FEATURE_FLAGS_RUNBOOK.md](docs/FEATURE_FLAGS_RUNBOOK.md)).

Nothing needs a deploy or a new build.

**`feature_flags` columns**

| Column | What it does |
|---|---|
| `key` | The flag's name: `paywall` or `rewardedAds` |
| `platform` | `ios` or `android` |
| `enabled` | `true` turns the flag on for that platform (from `min_build` up) |
| `min_build` | Lowest app build number that gets the flag (`CFBundleVersion` / `versionCode`, the `+N` of the version). `0` means every build |
| `description` | Free text: why the flag exists and what it gates. Shown only in the dashboard, never sent to the app |
| `updated_at` | Set automatically on every change |

**`feature_flag_testers` columns**

| Column | What it does |
|---|---|
| `flag_key` | The flag the tester always gets (`paywall` or `rewardedAds`) |
| `user_id` | The tester's account id. Look it up by email in `auth.users` (the SQL below does it for you) |
| `created_at` | When the tester was added (set automatically) |

`feature_flag_testers` has no reason or description column. A tester gets
the flag on every platform and build, even while it is disabled.

**Common changes** (SQL editor; from the runbook). Replace `ios` with
`android` for the other platform, `123` with the build number and
`you@example.com` with the real email, typed only into the SQL editor.

Turn `paywall` on for iOS from build 123 up (use `min_build = 0` for every
build):

```sql
update public.feature_flags
set enabled = true, min_build = 123
where key = 'paywall' and platform = 'ios';
```

Turn `paywall` off for iOS:

```sql
update public.feature_flags
set enabled = false
where key = 'paywall' and platform = 'ios';
```

Add yourself as a `paywall` tester by email (the account must exist; one
returned row means it worked, none means no such account or already a
tester):

```sql
insert into public.feature_flag_testers (flag_key, user_id)
select 'paywall', id
from auth.users
where lower(email) = lower('you@example.com')
on conflict (flag_key, user_id) do nothing
returning flag_key, user_id;
```

Check the current state:

```sql
select key, platform, enabled, min_build, updated_at
from public.feature_flags
order by key, platform;

select t.flag_key, u.email, t.created_at
from public.feature_flag_testers t
join auth.users u on u.id = t.user_id
order by t.flag_key, u.email;
```

Removing a tester, turning off both platforms at once, changing only
`min_build`, checking what an app gets with `curl` and adding a new flag
are in the [runbook](docs/FEATURE_FLAGS_RUNBOOK.md).

**Descriptions.** Give a flag (or a new one) its reason by editing the
`description` cell in the Table Editor, or with SQL (set it on both
platform rows):

```sql
update public.feature_flags
set description = 'Why this flag exists and what it gates'
where key = 'paywall';
```

**When it takes effect**

- Open apps pick the change up on their next start, or on resume (at most
  every 5 minutes).
- A tester keeps seeing the flag until removed from
  `feature_flag_testers`, whatever `enabled` says.
- Turning `paywall` off never removes Plus from a subscriber.
- `AppEnv.dev` and `AppEnv.prod` use the **same** Supabase project, so a
  change also affects local debug runs; override it locally with the
  defines (e.g. `--dart-define=FF_PAYWALL=false`).

Never commit tester ids or emails (the repository is public).

### Notifications per platform

- **Android**: asks for notification permission on Android 13+. Uses exact
  alarms if that permission is granted; otherwise inexact alarms, which can
  fire a few minutes late. Reminders are restored after a reboot.
- **iOS**: asks for alert/badge/sound permission the first time a habit has a
  reminder. Reminders also show while the app is in the foreground.
- **Permission and the guided setup** (both platforms): an account that
  goes through the guided setup is asked on its last step ("Two reminders
  per block": 15 minutes before, and at the start with Start focus); after
  that answer the Projects notifications never ask again on their own.
  Other accounts are asked when the first Projects reminder is scheduled.
  Starting a focus session asks once too (for "Block done").
- **Reminder check** (Android / iOS, [docs/NOTIFICATIONS.md](docs/NOTIFICATIONS.md)):
  the guided setup's last step sends a **test reminder** and only finishes
  after "I got it" or "Skip this check"; "It didn't arrive" opens a fix
  guide (iOS: notification settings, Focus, Scheduled Summary; Android:
  notification permission, Alarms & reminders, battery optimisation with
  Samsung "Sleeping apps", Do Not Disturb) and "Send another test". The
  same test is in **Settings › Check that reminders arrive**. Around **day
  10–14** the app silently re-checks once (permission, exact alarms,
  battery, pending reminders, reminders seen delivered) and, if something
  stopped, shows one dismissible warning on Today with a fix link (shown
  again once, 3 days later, only if still broken).
- **Missed notifications and the notifications list** (Android / iOS,
  [docs/NOTIFICATIONS.md](docs/NOTIFICATIONS.md)): a fire time that has
  passed is never handed to the OS. On app open / resume, what fired while
  the app was away goes into the **notifications list** (the bell in the
  Today header, with a dot while something is unread; `/notifications`,
  14 days / 100 items, on this device only, per account) and is cleared
  from the notification shade, so missed reminders no longer pop up one
  after the other. At most **one** is shown again, as a calm "While you
  were away" banner: the most recent one whose reason is still active (a
  block that has not ended, a habit not yet checked in today, …; the
  rules per kind are in the doc).
- **Web (limitation)**: browsers can't schedule notifications for a closed
  page without a push server, so **web reminders only work while the app is
  open in a tab**. When a reminder is due, the app shows an in-app banner,
  plus a browser notification if you allowed them. If the tab is closed,
  nothing fires. A reminder missed while the tab was asleep for more than 15
  minutes is skipped rather than replayed.
- **Projects notifications** use the same setup on Android and iOS (same
  plugin, channel, time zone handling and permission prompt). On web they
  are a no-op; Settings says so, and that browser reminders only fire while
  a tab is open.

### Projects notifications

Four kinds, each with a toggle in **Settings** (Profile → 🔔
Notifications, `/profile/settings`). All default to on, are stored on this
device only (hive box `project_notification_settings`, not synced), and
turning one off cancels its pending notifications at once.

| Kind | When | Skipped when |
|---|---|---|
| 🕒 Time block starts | At the start time of each session of a project time block (open-ended blocks included, within the rolling window); the title names the block label, or the project when it has none. With the focus timer (`FeatureFlags.focusTimer`) it carries a **Start focus** action | The session is marked attended, the project is archived |
| 🔔 15 minutes before | `kWorkSplitLeadTime` before each session start (behind `FeatureFlags.focusTimer`; hidden in Settings when off) | Same as the start; a lead already past is skipped |
| ⏳ Goal deadlines | 3 days before, 1 day before and on the morning of a goal's deadline, at **09:00** (`kProjectMorningHour`) | The goal is done, the project is archived |
| 📦 Plan task deliveries | The day before a plan task's delivery date, at **09:00** | The task is done, its goal is done, the project is archived, no delivery date |

Times already past are never scheduled. Copy is calm and plain (no game
talk) and rotates through a few variants (`project_notification_messages.dart`).

**Taps (focus timer on).** One place, `notificationTapLocation` in
`lib/features/notifications/notification_taps.dart`, reads every payload;
`NotificationsBootstrap` routes the result (a tap that launched the app
included):

| Payload | Tap / action | Opens |
|---|---|---|
| `project:<projectId>\|<timeBlockId>\|<yyyy-MM-dd>\|k=start\|s=<start>` (session start) | Plain tap or **Start focus** | `/focus/start?block=…&date=…` |
| `project:<projectId>\|<timeBlockId>\|<yyyy-MM-dd>\|k=lead\|s=<start>` (lead) | Plain tap | The project |
| `project:<projectId>\|\|<yyyy-MM-dd>\|k=deadline` / `k=plan_task` | Plain tap | The project |
| `focus:<sessionId>` ("Block done", "Break time — N min", "Back to work") | Plain tap | `/focus` |
| A habit id | Plain tap | Nothing (the app opens) |

Projects payloads are written and parsed by one class, `ProjectPayload`
(`notification_taps.dart`). `k=` is the kind and `s=` the session start in
minutes since the epoch; both are used only for the `reminder_opened`
analytics event (docs/ANALYTICS.md). The date is the session's original
date, or the deadline or delivery date. Unknown `key=value` parts are
ignored. The older forms `project:<projectId>` (any Projects reminder) and
`project:<projectId>|<timeBlockId>|<date>` (session start) still parse and
route as before. They stay on phones until the next re-plan, which runs on
every app open.

With the flag off there is no action, no lead reminder, and taps do not
navigate (as before). The action is an
`AndroidNotificationAction` (`showsUserInterface`) on Android and the
`session_start` `DarwinNotificationCategory` on iOS, registered by
`MobileNotificationScheduler`. The same targets exist as deep links:
`perseveo://focus` and `perseveo://focus/start?block=…&date=…`
(`widget_links.dart`, used by the router redirect).

**Exact alarms (Android).** Session starts and leads need to be on time,
so on Android they use exact alarms when `SCHEDULE_EXACT_ALARM` ("Alarms &
reminders") is granted, re-checked on every re-plan, and inexact alarms
otherwise. When it is off and one of those two toggles is on, Settings shows
a warning row whose **Allow** button opens the system screen (re-checked on
resume). `USE_EXACT_ALARM` is not declared: Play only allows it for
alarm-clock and calendar apps.

**Do Not Disturb access (Android).** `ACCESS_NOTIFICATION_POLICY` is
declared for the optional "Silence my phone during focus". It is a special
access the user grants in the system list (Settings opens it after a short
explanation); without it the app never touches Do Not Disturb. Not a Play
"sensitive permission" with its own declaration form today, but say what it
is for in the listing / review notes (see docs/store/play-data-safety.md).

**Rolling window and cap.** iOS keeps at most **64 pending notifications per
app, shared with the habit reminders**. Projects therefore schedule only the
next **14 days** (`kProjectNotificationWindow`), nearest first, capped at
**32 pending** (`kProjectNotificationCap`), leaving the other half for habits
(a daily habit uses 1, a weekdays habit up to 7, an every-N-days habit 12).
Later notifications are added as the window moves.

**When it re-plans.** On every local or synced change of projects, goals,
plan tasks and time blocks (`projectChangesProvider` /
`remoteProjectChangesProvider`), on attended marks, on a toggle change, on
app start and resume, and on sign-in / sign-out. Each re-plan schedules the
window and cancels every other pending id in the Projects range, which also
removes the notifications of deleted items.

**Ids.** Habit reminders use ids `[0, 2^30)`; Projects notifications use
`2^30 + (fnv1a(key) & 0x3FFFFFFF)` in `[2^30, 2^31)`, with a stable key per
occurrence (`split|<timeBlockId>|<date>`, `lead|<timeBlockId>|<date>`, `deadline|<goalId>|<3|1|0>`,
`task|<taskId>`). Each controller only cancels its own range, so project
notifications never cancel habit reminders and the other way round. Code:
`lib/features/projects/notifications/` (pure planner, controller, settings)
and `lib/features/settings/`.

## Advertising (AdMob)

Perseveo shows small Google AdMob banners on iOS and Android
(`google_mobile_ads`). **Web has no ads**, and neither do tests.

### Where ads appear

Ads are for **free accounts** (`Entitlements.showAds`); in Release A every
account is free, so everyone on iOS and Android sees them.

- **Today tab**: one inline ad between today's habit cards, after the 3rd,
  then after every 6 more (9th, 15th, ...), counted across the goal groups.
  With 1-2 habits, one ad after the last one; none when no habit is due.
  Ads always sit between whole cards, so never between a card and its
  check-in button. (`AdPlacement.habitsList`; the All habits list at
  `/habits` has no ads.)
- **Habit details**: one ad under the monthly calendar, above the actions.
  (`AdPlacement.habitDetails`)
- **Week tab** (Week view only): one adaptive banner under the Week grid,
  outside it, never inside the grid or next to the Earlier / Later strips or
  the day headers (16 pt of extra space under "Later"). The Month view has
  none. (`AdPlacement.weekView`)
- **Goal screen** (`/projects/:id/goals/:gid`, saved goals): one ad under
  the plan, 16 pt clear of the last task's tick / remove buttons. Never on
  the new-goal wizard. (`AdPlacement.goalDetails`)
- **Block done**: when a focus session finishes, `/focus` shows a calm
  summary (minutes focused, attended yes / no, *Back to Today*) with one ad
  under it, 40 pt below the button. Never while a session runs or is
  paused, and none after *Stop without counting it*.
  (`AdPlacement.focusDone`)
- **Nowhere else**: never on login, splash, profile, settings, create or
  edit screens, the wizards (`/welcome`, the new-goal wizard), the focus
  timer while it runs, the Today "What to do now" card, the plans-change
  sheet, the Projects list, a project's screen, or at app open. **No
  interstitials.** Ads keep clear of frequently tapped buttons (AdMob's
  accidental-click policy, `adGapAbove` in `ad_placement.dart`).
- **Rewarded ads** are opt-in only and not wired to any button yet (see
  *Rewarded ads and day passes* below).

Each ad sits in a rounded frame about 85% as wide as a habit card, centred,
with a small "Ad" label. Banners load lazily (when the slot is first laid
out) and take no space until they load, so a failed ad collapses cleanly. The
list uses an inline adaptive banner (max 100 pt tall), the Week view a short
inline adaptive banner (max 60 pt); habit details, goal and Block done use a
medium rectangle (300x250) when it fits, else an inline adaptive banner.

### Where the IDs live

All AdMob IDs are listed in one place, `lib/core/config/env.dart`
(`admobEnvs`, per environment). **Release builds (prod) use the real banner
units; debug/profile builds (dev) use Google's official test units**, which
always serve test ads and are safe to click. Never click your own real ads:
AdMob can suspend the account for it. `--dart-define=ENV=dev|prod` forces an
environment (see *Environment config*).

| What | Release (prod) | Debug (dev) |
|---|---|---|
| iOS app ID | `ca-app-pub-5156448354942178~4999843447` | same (real) |
| Android app ID | `ca-app-pub-5156448354942178~1318609576` | same (real) |
| iOS Habits list banner | `ca-app-pub-5156448354942178/9628344434` | test `ca-app-pub-3940256099942544/2934735716` |
| iOS Habit details banner | `ca-app-pub-5156448354942178/4842921616` | test `ca-app-pub-3940256099942544/2934735716` |
| Android Habits list banner | `ca-app-pub-5156448354942178/3303618395` | test `ca-app-pub-3940256099942544/6300978111` |
| Android Habit details banner | `ca-app-pub-5156448354942178/3338268258` | test `ca-app-pub-3940256099942544/6300978111` |
| iOS Week view banner | `ca-app-pub-5156448354942178/9499501204` | test `ca-app-pub-3940256099942544/2934735716` |
| iOS Goal details banner | `ca-app-pub-5156448354942178/9539863807` | test `ca-app-pub-3940256099942544/2934735716` |
| iOS Focus done banner | `ca-app-pub-5156448354942178/3089684723` | test `ca-app-pub-3940256099942544/2934735716` |
| Android Week view banner | `ca-app-pub-5156448354942178/3771522648` | test `ca-app-pub-3940256099942544/6300978111` |
| Android Goal details banner | `ca-app-pub-5156448354942178/3166027141` | test `ca-app-pub-3940256099942544/6300978111` |
| Android Focus done banner | `ca-app-pub-5156448354942178/4969054242` | test `ca-app-pub-3940256099942544/6300978111` |
| iOS Rewarded | **not created yet**: test `ca-app-pub-3940256099942544/1712485313` | test (same) |
| Android Rewarded | **not created yet**: test `ca-app-pub-3940256099942544/5224354917` | test (same) |

Until the rewarded units exist, release builds use Google's TEST rewarded
units (they serve "Test Ad" ads, never real ones). The release CI
(`.github/workflows/release.yml`) passes no AdMob defines: the real IDs are
read from `env.dart`, so adding them there is enough.

#### Ad units to create

In AdMob, under each app (*Apps > Perseveo (iOS)* / *Perseveo (Android)* >
*Ad units > Add ad unit*), create these, then paste each ID into
`admobProdIds` in `lib/core/config/env.dart` (field in the last column):

| Name | Format | Platform | `env.dart` field | Status |
|---|---|---|---|---|
| Week view | Banner | iOS | `iosWeekViewUnitId` | **created**: `ca-app-pub-5156448354942178/9499501204` |
| Week view | Banner | Android | `androidWeekViewUnitId` | **created**: `ca-app-pub-5156448354942178/3771522648` |
| Goal details | Banner | iOS | `iosGoalDetailsUnitId` | **created**: `ca-app-pub-5156448354942178/9539863807` |
| Goal details | Banner | Android | `androidGoalDetailsUnitId` | **created**: `ca-app-pub-5156448354942178/3166027141` |
| Focus done | Banner | iOS | `iosFocusDoneUnitId` | **created**: `ca-app-pub-5156448354942178/3089684723` |
| Focus done | Banner | Android | `androidFocusDoneUnitId` | **created**: `ca-app-pub-5156448354942178/4969054242` |
| Day pass (rewarded) | Rewarded (reward: 1 `day_pass`; server-side verification off) | iOS | `iosRewardedUnitId` | **to create** (test unit until then) |
| Day pass (rewarded) | Rewarded (same) | Android | `androidRewardedUnitId` | **to create** (test unit until then) |

The six banners are created and set in `env.dart`. The rewarded units are
only needed once `FF_REWARDED_ADS` ships on.

The native SDKs read the **app IDs** before any Dart code runs, so they are
also set natively, for every build: `GADApplicationIdentifier` in
`ios/Runner/Info.plist` and `com.google.android.gms.ads.APPLICATION_ID` in
`android/app/src/main/AndroidManifest.xml` (keep them in sync with
`admobIosAppId` / `admobAndroidAppId` in `env.dart`). Google's test unit IDs
work with a real app ID, so the app IDs never switch per build. These IDs
are public identifiers (they ship in the app), not secrets.

Unit IDs can be overridden per build without editing code:

```sh
flutter run \
  --dart-define=ADMOB_IOS_HABITS_LIST_UNIT_ID=ca-app-pub-XXXX/YYYY \
  --dart-define=ADMOB_ANDROID_HABITS_LIST_UNIT_ID=ca-app-pub-XXXX/YYYY \
  --dart-define=ADMOB_IOS_HABIT_DETAILS_UNIT_ID=ca-app-pub-XXXX/YYYY \
  --dart-define=ADMOB_ANDROID_HABIT_DETAILS_UNIT_ID=ca-app-pub-XXXX/YYYY
# likewise ADMOB_{IOS,ANDROID}_{WEEK_VIEW,GOAL_DETAILS,FOCUS_DONE,REWARDED}_UNIT_ID
flutter run --dart-define=ADS_ENABLED=false   # no ads at all
```

### Real ads: status and remaining steps

Done: the AdMob apps (iOS and Android) and their two **Banner** units
(*Habits list*, *Habit details*) exist, and their IDs are wired in as above.
**Rename caveat:** those apps were registered for the old package
`com.vvs.habitquest`. After the rename to `ro.csm.perseveo` (Perseveo), add
new AdMob apps for `ro.csm.perseveo` (iOS and Android) and replace the app
and unit IDs in `lib/core/config/env.dart`, `ios/Runner/Info.plist` and
`android/app/src/main/AndroidManifest.xml`. Still to do:

1. In AdMob, *Privacy & messaging*: create and publish the **GDPR**
   (European regulations) message for both apps, the **US state
   regulations** message and (optional, iOS) the **IDFA explainer**.
   Follow [docs/ADMOB_CONSENT.md](docs/ADMOB_CONSENT.md): it has the
   click-by-click steps, the recommended settings, the S24 Ultra debug test
   and the follow-up checklist. The app side is done; this step is console
   only. The messages need the privacy policy URL to be live.
2. **app-ads.txt** (AdMob app verification): the line AdMob shows under
   *Apps > View all apps > app-ads.txt*,
   `google.com, pub-5156448354942178, DIRECT, f08c47fec0942fa0`, is hosted at
   the root of both possible developer websites:
   `https://perseveo.csmf.ro/app-ads.txt` (this repo,
   `web-app/public/app-ads.txt`, deployed by Vercel on merge to `main`) and
   `https://www.csmf.ro/app-ads.txt` (csmf repo, `apps/web/public/app-ads.txt`).
   To update it, edit both files (one entry per line, trailing newline) and
   deploy both sites; see
   [web-app/README.md](web-app/README.md#app-adstxt-admob).
   Without it AdMob limits ad serving for the apps.
3. Until AdMob has reviewed the apps, real units may return no fill; release
   builds then simply show no banner (the slot collapses).

### Consent and privacy

- At app start (after the first frame) the app runs **Google UMP**
  (`ConsentInformation` / `ConsentForm`): it refreshes the consent
  requirement and shows the consent form when required (EU/UK). No ad is
  requested and the Mobile Ads SDK is not started before this finishes. If
  UMP says ads may not be requested, no ads are shown.
- On **iOS**, the **App Tracking Transparency** prompt follows UMP
  (`NSUserTrackingUsageDescription` in `Info.plist`). If tracking is not
  authorised, or the consent status is unresolved, ads are requested as
  **non-personalised**. EU users who decline in the UMP form get limited /
  non-personalised ads automatically (the SDK reads the IAB TCF consent string
  UMP stores).
- **Privacy options entry**: when UMP reports that a privacy options entry
  point is required (EEA/UK, regulated US states), **Settings > Privacy >
  Ad privacy choices** (also on the **Your privacy** screen) re-opens the
  UMP form
  (`ConsentForm.showPrivacyOptionsForm`), so users can change or withdraw
  consent, or opt out of "sale/sharing" in the US.
- If an **IDFA explainer** is published, UMP shows it and then Apple's ATT
  prompt itself. The app's own ATT request then finds the status already
  decided and doesn't prompt again.
- **Debug-only consent testing**: `--dart-define=ADS_CONSENT_DEBUG_GEOGRAPHY=eea|us|other`,
  `ADS_CONSENT_TEST_DEVICE_ID=<hashed id>` (UMP `ConsentDebugSettings`) and
  `ADS_CONSENT_RESET=true` (`ConsentInformation.reset()` at start). Debug
  builds also have a *Reset ad consent (debug)* tile in Settings. Release
  builds ignore all of these (`kReleaseMode`, see
  `lib/features/ads/ad_consent_debug.dart`). The steps (adb, the logcat
  line with the hashed id) are in
  [docs/ADMOB_CONSENT.md](docs/ADMOB_CONSENT.md#4-test-the-consent-form-on-the-galaxy-s24-ultra-debug-build).
  ```sh
  flutter run -d <device> \
    --dart-define=ADS_CONSENT_DEBUG_GEOGRAPHY=eea \
    --dart-define=ADS_CONSENT_TEST_DEVICE_ID=<hashed id> \
    --dart-define=ADS_CONSENT_RESET=true
  ```
- `Info.plist` lists Google's `SKAdNetworkItems` (from
  <https://developers.google.com/admob/ios/3p-skadnetworks>; refresh it when
  Google updates the list).
- Android needs `minSdk` 24 (set in `android/app/build.gradle.kts`).
- iOS builds with Swift Package Manager (see [iOS dependencies](#ios-dependencies-swift-package-manager)).
  `ios/Flutter/{Debug,Release}.xcconfig` set
  `CLANG_ALLOW_NON_MODULAR_INCLUDES_IN_FRAMEWORK_MODULES = YES`, because the
  plugin's headers include the Google Mobile Ads SDK's non-modular private
  headers, which current Xcode otherwise rejects.

### Code

**Who sees ads:** ads show only when `adsVisibleProvider` is true, that is
when the account's `Entitlements.showAds` is true (free plan) **and** the
build allows ads (`ADS_ENABLED` is not off). `AdSlot` renders nothing and
`AdsBootstrap` skips consent/ATT otherwise. Perseveo Plus subscribers
(RevenueCat entitlement `plus`, trial included; `entitlementsProvider` in
`lib/features/entitlements/`, [docs/PLUS.md](docs/PLUS.md)) see no ads;
everyone else sees them as before.

`lib/features/ads/`: `AdService` (interface), `NoopAdService` (web, tests,
`ADS_ENABLED=false`, desktop), `GoogleAdService` (consent + banners,
`platform_ad_service_mobile.dart`, only compiled off the web), `AdSlot` /
`AdFrame` (the widget and its look), `AdsBootstrap` (starts consent from
`main.dart`), `ConsentDebugConfig` (`ad_consent_debug.dart`, the debug-only
consent defines), `AdPrivacyTiles` (the ad rows of Settings › Privacy). Widget tests override `adServiceProvider` with
`test/helpers/fake_ad_service.dart`, which renders a placeholder box and
fakes rewarded ads.

#### Rewarded ads and day passes

Behind `FF_REWARDED_ADS` (`FeatureFlags.rewardedAds`, **off** by default)
and only for free accounts with ads on (`rewardedAdsAvailableProvider`).
Opt-in only: a rewarded ad is shown only after the user taps an explicit
"Watch an ad to unlock for a day" offer; never on a timer, at app open or
as an interstitial.

- `AdService.loadRewarded()` / `showRewarded(onReward:)`: load and show one
  rewarded ad after consent (UMP / ATT, like banners); the callback fires
  once when the reward is earned. The no-op service (web, tests, ads off)
  never shows one.
- `DayPassStore` (`lib/features/entitlements/day_pass.dart`): per feature
  key, until when it is unlocked (`unlockedFeaturesUntil`), stored on the
  device only (hive box `day_passes`). A grant lasts 24 h.
- `RewardedDayPass` (`lib/features/ads/rewarded_day_pass.dart`) ties them
  together: `unlock(DayPassFeature.forecast)` shows the ad and grants the
  pass on reward.

No button uses it yet: there is no Plus-only feature (the forecast #66 and
the printable week #68 come later). Such a feature checks
`plan != Plan.free || ref.read(dayPassStoreProvider).isUnlocked(key)` and,
when locked and `rewardedDayPassProvider.available`, may offer the ad.

## Perseveo Plus (subscriptions)

Free = one active project, with ads. Plus = unlimited projects, no ads,
every home-screen widget and the Pomodoro widget; monthly or yearly
auto-renewable subscriptions with a 2-week free trial, through RevenueCat
(`purchases_flutter`). Behind the **remote** `paywall` flag (off until the
server turns it on; see *Feature flags* > *Remote flags*) and only active
in builds with `--dart-define=REVENUECAT_IOS_KEY` /
`REVENUECAT_ANDROID_KEY`. The paywall is `/plus` (deep link
`perseveo://plus`). Existing users who already have several projects keep
them all. Plans, rules, code map and Cosmin's store / RevenueCat setup
checklist: [docs/PLUS.md](docs/PLUS.md).

## Product analytics (PostHog)

The app sends product analytics to **PostHog EU cloud**
(`https://eu.i.posthog.com`): screen views (by route template, never ids),
a short list of product events (sign-up/in/out, onboarding, project / goal /
time block / habit created, focus started / finished / abandoned, the
"plans change" choice, plan export, account deletion) and errors/crashes.
No session replay, no tap autocapture, no feature flags. Users are
identified by their **Supabase user id only**, never the email or name.
Full event list, properties and rules: **[docs/ANALYTICS.md](docs/ANALYTICS.md)**.

- **Key**: `--dart-define=POSTHOG_API_KEY=phc_...`, read in
  `lib/core/config/env.dart`. It is not in the repo. Without it (tests,
  local runs) the app uses a no-op service and sends nothing. The release CI
  passes the `POSTHOG_API_KEY` secret (see [Secrets](#secrets)).
- **Consent**: in the EEA/UK (Google UMP says consent is required), and
  wherever UMP did not run (web, ads off), analytics stays **off** until the
  user says yes in a one-time prompt shown right after the UMP form;
  elsewhere it is **on** by default. **Settings → Privacy → "Share anonymous
  usage analytics"** opts out or back in at any time (stored on the device).
- **Run locally with analytics**: `flutter run --dart-define=POSTHOG_API_KEY=phc_...`.
- **Code**: `lib/core/analytics/` (the `Analytics` interface, PostHog
  backend, no-op, fake, router observer, error handlers) and
  `lib/features/analytics/` (consent, prompt, Settings switch, bootstrap).
  Tests override `analyticsProvider` with `FakeAnalytics`.
- **Privacy**: PostHog (EU) is listed as a processor in the privacy policy
  (`web-app` `/privacy` and `confirm-pages/privacy.html`); the store
  answers are in `docs/store/` and must be updated in Play Console and App
  Store Connect by hand.

## Email confirmation

The live Supabase project (`fwikodmrfoorbstmkedx`) has email confirmations
**on**: after signing up, the user must click the link in the email before
they can log in.

**Pages.** Two static pages (plain HTML/CSS, no build, no secrets) live in
[`confirm-pages/`](confirm-pages/) and are published on GitHub Pages from the
`gh-pages` branch of
[firtacosmingmail/Perseveo](https://github.com/firtacosmingmail/Perseveo):

- success: <https://firtacosmingmail.github.io/Perseveo/>
- error: <https://firtacosmingmail.github.io/Perseveo/error.html?reason=expired|invalid|missing>

The old `cf-latch/habit-quest-pages` repo is no longer used and can be deleted.

**Flow today (Supabase's default email template).** The free tier with the
built-in email provider does not allow custom templates, so the email still
uses Supabase's default `{{ .ConfirmationURL }}`: Supabase Auth
(`/auth/v1/verify`) confirms the email and redirects to `redirect_to`, which
`auth-register` sets to the success page (`emailRedirectTo` = the
`CONFIRM_SUCCESS_URL` secret). On failure Supabase appends
`#error_code=otp_expired`, and the success page forwards to `error.html`.

**Flow with the custom template (once custom SMTP is configured).**
`supabase/templates/confirmation.html` links to the `auth-confirm` Edge Function
(`verify_jwt = false`):
`https://fwikodmrfoorbstmkedx.supabase.co/functions/v1/auth-confirm?token_hash={{ .TokenHash }}&type=signup`.
It calls `verifyOtp` and 303-redirects to the success page, or to
`error.html?reason=...`. Edge Functions can't serve HTML (GET `text/html` is
rewritten to `text/plain`), which is why the pages are hosted separately. To
switch to this flow: set up SMTP (for example Resend or Brevo free tiers) in the
dashboard, uncomment `[auth.email.template.confirmation]` in
`supabase/config.toml`, and push only the auth config (see the caveat below).

**Secrets** (function secrets, not in the repo):

```bash
supabase secrets set --project-ref fwikodmrfoorbstmkedx \
  CONFIRM_SUCCESS_URL=https://firtacosmingmail.github.io/Perseveo/ \
  CONFIRM_ERROR_URL=https://firtacosmingmail.github.io/Perseveo/error.html
supabase functions deploy auth-confirm --no-verify-jwt
supabase functions deploy auth-register --no-verify-jwt
```

If the secrets are unset, `auth-confirm` answers in plain text and
`auth-register` falls back to the success page URL.

**Redeploying the pages.** Edit `confirm-pages/`, copy the changed files to the
root of the `gh-pages` branch of firtacosmingmail/Perseveo, commit and push
that branch. GitHub Pages rebuilds in a minute or so.

**Auth settings on the live project:** `site_url` is the success page, and the
redirect allow-list holds both page URLs, the `auth-confirm` URL and
`habitquest://auth-callback` (the old scheme). After the rename,
`perseveo://auth-callback` must be **added** to the live list (dashboard:
Authentication > URL Configuration); `config.toml` already lists both.

**Config push caveat.** `supabase config push` pushes the **whole**
`config.toml` (API, DB, storage, all auth settings) and does **not** stop when
you answer "n" to its prompt. `config.toml` has been aligned with the remote
(`enable_confirmations = true`, `otp_length = 8`, `max_frequency = "1m0s"`,
MFA TOTP on), but the CLI defaults can still drift. Prefer the Management API
for single auth fields:

```bash
curl -X PATCH https://api.supabase.com/v1/projects/fwikodmrfoorbstmkedx/config/auth \
  -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" -H "Content-Type: application/json" \
  -d '{"site_url":"https://firtacosmingmail.github.io/Perseveo/"}'
```

`SUPABASE_ACCESS_TOKEN` is the token `supabase login` saved. On macOS it is in
the Keychain (service "Supabase CLI"). Depending on the CLI version it is stored
either as plain `sbp_…` or as `go-keyring-base64:<base64>`; this handles both:

```bash
R=$(security find-generic-password -s "Supabase CLI" -w)
case $R in go-keyring-base64:*) R=$(printf %s "${R#go-keyring-base64:}" | base64 -d);; esac
export SUPABASE_ACCESS_TOKEN=$R; unset R
```

Never print or commit it.

**Pages address after the repo rename.** The GitHub repo was renamed from
`HabitQuest` to `Perseveo`, so the pages moved from
`https://firtacosmingmail.github.io/HabitQuest/` (now 404) to
`https://firtacosmingmail.github.io/Perseveo/`. The repo files use the new
address. **Done on the live project on 2026-12-01:** `site_url` and the
github.io entries of the redirect allow-list (`uri_allow_list`) now point
to `https://firtacosmingmail.github.io/Perseveo/`, and the
`CONFIRM_SUCCESS_URL` / `CONFIRM_ERROR_URL` secrets were updated to the
`/Perseveo/` pages. Checked: `auth-confirm` with a bad token redirects to
`…/Perseveo/error.html`, which returns 200. The commands used (auth config
first, so the new `redirect_to` is allowed, then the secrets) are kept
here for reference and for a rollback:

```bash
# 1. token: see above (never print it)
# 2. site_url + uri_allow_list only; body: docs/pages_rename_patch.json
curl -sS -X PATCH https://api.supabase.com/v1/projects/fwikodmrfoorbstmkedx/config/auth \
  -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" -H "Content-Type: application/json" \
  --data-binary @docs/pages_rename_patch.json -o /dev/null -w "%{http_code}\n"
# 3. function secrets (running functions pick them up without a redeploy)
supabase secrets set --project-ref fwikodmrfoorbstmkedx \
  CONFIRM_SUCCESS_URL=https://firtacosmingmail.github.io/Perseveo/ \
  CONFIRM_ERROR_URL=https://firtacosmingmail.github.io/Perseveo/error.html
```

`uri_allow_list` is replaced as a whole, so the body repeats the
`auth-confirm` URL and `habitquest://auth-callback`. Rollback: the same PATCH
and `secrets set` with `/HabitQuest/` in place of `/Perseveo/`.

**Rebranding the auth emails** (HabitQuest → Perseveo): see
[`docs/EMAIL_REBRAND.md`](docs/EMAIL_REBRAND.md) for what the live emails say,
the PATCH body, and the `gh-pages` republish.

**Testing by hand.** Sign up in the app with a real address, open the email,
tap the link, check that the "Email confirmed! 🎉" page appears, then log in
in the app. The built-in email provider sends only a few emails per hour.

## Profile & account

Tap the person icon at the top right of the Today tab to open
`/profile` (`lib/features/profile/`). The Logout button lives there too,
behind a confirmation.

- **Settings** (🔔 Notifications → `/profile/settings`): the Projects
  notification toggles (see [Projects notifications](#projects-notifications)),
  the Android exact-alarm warning row, **Your data → Export my plan**
  ([docs/EXPORT.md](docs/EXPORT.md)) and **Privacy**: the analytics switch,
  the ad privacy options entry (when Google's consent tool asks for one)
  and **Your privacy** (`/profile/settings/privacy`,
  `lib/features/settings/privacy_screen.dart`), a plain-language screen:
  Calendar (the app doesn't access the device calendar), Ads (what AdMob
  may collect, personalised vs non-personalised, how to turn ad tracking
  off: the UMP form when required, iOS Tracking, Android ad ID), Analytics
  (the same switch) and links to `https://perseveo.csmf.ro/privacy` and
  `/delete-account` (opened with `url_launcher` through
  `externalLinkOpenerProvider`, faked in tests). Keep its text in line with
  the privacy policy and `docs/store/`.
- **Header**: avatar initials (from the display name, else the email), the
  display name with an inline ✏️ edit (trimmed, 1–50 characters), and the
  email.
- **Member since** and **Sign-in method** ("Email & password", "Google",
  "Apple"), from `GET /profile`.
- **Change password** (hidden for accounts without a password, such as
  Google/Apple sign-ins): current, new and confirm fields, checked in the
  app (6–72 characters, different from the current one, matching) and on the
  server (wrong current password → shown on that field). Supabase revokes the
  existing sessions when the password changes, so the app signs in again with
  the new password straight away.
- **Danger zone → Delete account**: a dialog explains what goes, and you must
  type `DELETE`. The server deletes your focus sessions, session overrides,
  goal profiles, session marks, plan tasks, consistent actions, time
  blocks, goals, projects, check-ins, habits, game state and profile, then
  the auth user (`USER_TABLES` in
  `supabase/functions/_shared/supabase_account.ts`; the three Release A
  tables only once that backend is deployed). Saved quotes (`quote_loves`)
  are not in that list: they go with the auth user through their
  `on delete cascade` foreign key. The dialog lists habits and check-ins,
  projects and goals, plans and time blocks, focus sessions, setup answers
  and saved quotes. The app then wipes everything it keeps on the
  device (habits, check-ins, game state, sync queue, sync cursors and the
  owner marker), cancels scheduled reminders, clears the session and shows
  "Your account was deleted" on the login screen. Offline, the dialog says
  "You need to be online to delete your account" and nothing is deleted.

Backend: the `profile`, `auth-change-password` and `account-delete` Edge
Functions (contract in [supabase/API.md](supabase/API.md#account)). They
check the caller's token in code and read or write the user's rows with the
caller's JWT, so RLS applies; the user is always the token's user, never an
id from the request. Only `account-delete` uses the service role key, for
`auth.admin.deleteUser`: Supabase provides `SUPABASE_SERVICE_ROLE_KEY` to
deployed functions, so it stays on the server and is never in the app.

Deploy them with:

```sh
supabase functions deploy profile auth-change-password account-delete \
  --no-verify-jwt --project-ref fwikodmrfoorbstmkedx
```

In code, the app talks to them through `AccountApi` (`HttpAccountApi`;
`FakeAccountApi` in tests), and `LocalDataWiper` does the local cleanup.

### Delete account on the web (`web-app/`)

The stores need a web address for account deletion, so
[`web-app/`](web-app/README.md) is a small Next.js site (its own
`package.json`, pnpm, tests; separate from the Flutter app), **live at
https://perseveo.csmf.ro** since 2026-12-07. It is its own Vercel project
(`perseveo`, also at `perseveo.vercel.app`; Root Directory `web-app`,
Next.js, production branch `main`, so every merge to `main` redeploys it),
separate from the csmf.ro project. DNS: a `CNAME perseveo` record at the
csmf.ro DNS host (myhost.ro) pointing to Vercel; the certificate is
Vercel's (Let's Encrypt, renewed automatically).

- `/delete-account`: the user enters their email and gets a sign-in link
  (`signInWithOtp`, `shouldCreateUser: false`, PKCE; the page always shows the
  same neutral message). The link opens `/delete-account/callback`, which
  shows the account's email and what gets deleted, requires typing `DELETE`,
  then calls the same `account-delete` function as the app and signs out.
  Fallback for "Hide My Email" addresses: email vvsoftware2022@gmail.com.
- `/privacy`: the privacy policy (same text as `confirm-pages/privacy.html`;
  section 10 also names the web page).
- Env (Vercel → Production): `NEXT_PUBLIC_SUPABASE_URL`,
  `NEXT_PUBLIC_SUPABASE_ANON_KEY` (anon key only, never the service-role key).
- **Done on the live project on 2026-12-07:**
  `https://perseveo.csmf.ro/delete-account/callback` was added to the auth
  redirect allow list (`uri_allow_list` only, body
  `docs/delete_account_allow_list_patch.json`; the four existing entries
  are kept). Checked: `/`, `/privacy`, `/delete-account` and
  `/delete-account/callback` return 200 over HTTPS, and the callback page
  is `noindex, nofollow`. The deploy steps are in
  [web-app/README.md](web-app/README.md#deploy-vercel).
- Store URLs: Play *Data safety → Delete account URL*
  `https://perseveo.csmf.ro/delete-account`; privacy policy
  `https://perseveo.csmf.ro/privacy` (`https://csmf.ro/perseveo/privacy`
  still works too).
- Live store listings, linked from the site with the official badges (hero,
  closing band, `/support`, footer) and the Safari Smart App Banner:
  App Store https://apps.apple.com/app/perseveo/id6840350118 (app id
  `6840350118`), Google Play
  https://play.google.com/store/apps/details?id=ro.csm.perseveo. Config:
  `web-app/lib/stores.ts`.

## Quotes

Code: `lib/features/quotes/`, model `lib/data/models/quote.dart`, client
`lib/data/remote/*quotes_api.dart`. Backend: the `quotes` and `quote-loves`
Edge Functions (contract in [supabase/API.md](supabase/API.md#quotes)).

**On Today.** Release A had removed the Quote of the day card (then on the
Habits tab) and the new Today screen never showed it; it is back as a calm
card at the top of Today (`TodayQuoteCard`,
`lib/features/quotes/widgets/today_quote_card.dart`), for every signed-in
user, right after the first login too. It renders nothing (no gap, no
error, no snackbar) while there is no quote: first load, offline with
nothing cached, the `quotes` function failing, or no quotes on the server.
A cached quote for today shows offline. The signed-out public quote screen
(`/quote`) and the Daily quote widget stay retired; `/quote` and
`perseveo://quotes` open Today. Also: **Saved quotes** from Profile →
Inspiration, the Quotes screen (from the Today card), the providers and
cache below, and the backend functions. Today's quote also fills the
widget snapshot's `quote` field (kept for format compatibility).

- **Quote of the day** (`todayQuoteProvider`): fetched with
  `GET /quotes?date=yyyy-MM-dd` for the **local** calendar day
  (`todayProvider` + `dateKey`), so it changes at local midnight. When the
  server has a quote scheduled that day it is returned; otherwise the
  server picks a fallback deterministically, so everyone sees the same
  quote. The Today card shows it.
- **Quotes screen** (`/quotes`, opened from the Today card): today's quote and the
  scheduled quotes of the past 30 local days (`GET /quotes?from=&to=`,
  newest first; days without a scheduled quote are not listed), each with a
  heart. Pull to refresh. Links to Saved quotes (♥ in the app bar and a
  button).
- **Saved quotes** (`/quotes/saved`, from the Quotes screen and from
  Profile → Inspiration): the loved quotes, newest love first
  (`GET /quote-loves`), each with a heart to unlove. Empty state via
  `MessageView`.
- **Love / unlove** (`POST /quote-loves {quoteId}`,
  `DELETE /quote-loves?quoteId=`) are optimistic: the heart flips and the
  Saved list updates at once on every screen; if the call fails both are
  rolled back and a snackbar says so. A second tap on the same quote while
  its call is in flight is ignored.
- **Offline**: today's quote and the saved list are kept on the device in
  the hive box `quotes_cache` and shown first, then refreshed from the
  server. The box belongs to one user (loved flags are per user); it is
  cleared when another account reads it. Past days are not cached.
- **No ads** on the Quotes and Saved quotes screens.

## Home-screen widgets

Four widgets on iOS and Android: **Today's habits** (what the Today tab
lists: today's habits of the active goals plus the unlinked ones, with
check-off), **Work split** (the week's blocks) and **Focus** (the running
focus session's countdown, frozen while paused, or the next block; tap
opens `/focus`), and the Plus **Pomodoro** widget (Start a 25 / 50 / 90 /
custom-minute countdown right on the home screen, default 50; Stop / Reset;
"Pomodoro done" notification; iOS 17+; tap opens `/pomodoro`). **Plus
gate:** every widget shows a locked preview ("Unlock with Plus", opens
`perseveo://plus`) only when the build can sell Plus (the `paywall` flag on and
purchases available; it follows a remote change live) **and** the account is not on Plus; otherwise they
render normally (docs/WIDGETS.md "Plus gate"). The **Daily quote** widget is retired: a placed one shows
"This widget is retired" and opens the app; Android hides it from the
picker, iOS lists it as "Daily quote (retired)". Release A summary:
[docs/WIDGETS.md › Release A](docs/WIDGETS.md#release-a-implementation-plan-phase-4).

The Dart widget bridge (`lib/features/widgets_bridge/`, package
`home_widget`) writes a snapshot of today's habits, the focus state and
today's quote to shared storage (App Group `group.ro.csm.perseveo` on iOS,
`HomeWidgetPreferences` on Android), refreshes the widgets, and applies
check-offs made on a widget through `HabitService`, so XP, streaks and sync
stay correct. Widget check-offs are queued by home_widget's background
callback and applied by the app on its next start or resume, or at once if
it is running. It does nothing on web. The contract for the native widgets
(keys, JSON, widget names, deep links, toggle mechanism) is in
[docs/WIDGETS.md](docs/WIDGETS.md).

**Work split widget.** The app also writes a second snapshot,
`hq_widget_worksplit_v1`: the project sessions (time, project, colour,
label, attended) and goal deadlines of this and next week and month, so the
"Work split" widget can show Today, Week or Month and roll over at midnight
on its own. Its taps use `perseveo://calendar/work-split?date=yyyy-MM-dd`
(the Week tab on that week, `/week?date=`) and
`perseveo://projects/<id>`
([docs/WIDGETS.md › Work split widget](docs/WIDGETS.md#work-split-widget);
native: `WorkSplitWidgetReceiver` on Android, kind `WorkSplitWidget` on
iOS).

**Focus widget.** Reads the `focus` object of the main snapshot (snapshot
version 2), rewritten on every focus event; the countdown ticks natively
(a RemoteViews `Chronometer` on Android, `Text(timerInterval:)` on iOS) with
no app running ([docs/WIDGETS.md › Focus widget](docs/WIDGETS.md#focus-widget)).
Since snapshot version 4 it also shows the soonest active goal's
**countdown** ("37 days left · Exam", the same rule as Today) as a last
line in its stacked layout (Android: three rows, or the empty state; iOS:
medium, and small's empty state); tapping it opens that goal's screen
([docs/WIDGETS.md › Countdown](docs/WIDGETS.md#countdown-snapshot-v4)).

### Android widgets

Two widgets live in `android/app/src/main/kotlin/ro/csm/perseveo/widgets/`.
Both read only the `hq_widget_snapshot` JSON from `HomeWidgetPreferences`:

| Widget | Receiver | Content | Taps |
|---|---|---|---|
| **Today's habits** | `TodayHabitsWidgetReceiver` | Header ("Today's habits", done/total), then a scrollable list of today's due habits: emoji, name and a checkbox in the habit's colour (done rows are struck through) | Header → `perseveo://open`. Row/checkbox → check-off in the background, the app does not open |
| **Daily quote** | `DailyQuoteWidgetReceiver` | "Quote of the day", the quote and its attribution, **signed in or not** | Anywhere → `perseveo://quotes` (signed out: the public quote screen) |

- **Why Jetpack Glance, not RemoteViews.** `home_widget` 0.10 already
  depends on `androidx.glance:glance-appwidget:1.2.0` (as an `api`
  dependency) and ships the Glance glue we need:
  `HomeWidgetGlanceWidgetReceiver` (redraws on `HomeWidget.updateWidget`),
  `HomeWidgetGlanceStateDefinition` (reads the shared prefs) and generated
  previews. With Glance a scrollable list is a `LazyColumn`. With RemoteViews
  it needs a `RemoteViewsService`/`RemoteViewsFactory` and fill-in
  `PendingIntent` templates on API < 31. Glance also supports minSdk 24 and
  gives us responsive sizes and day/night colours. The only build change is
  the Kotlin Compose compiler plugin (`org.jetbrains.kotlin.plugin.compose`,
  same version as Kotlin, 2.2.20) and `buildFeatures.compose = true`.
- **Check-off.** A row tap sends the same broadcast as
  `HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse(toggleUri))`,
  using Glance's `actionSendBroadcast` to `HomeWidgetBackgroundReceiver`
  (action `es.antonborri.home_widget.action.BACKGROUND`, data = the habit's
  `toggleUri`). The Dart `widgetInteractivityCallback` runs headless. It
  flips `done` in the snapshot, queues the toggle and calls `updateWidget`,
  so the row redraws without the app opening. The first tap after a cold
  start can take a second or two while the background Flutter engine starts.
  The whole row is the touch target, which is bigger than the 24 dp box.
- **States.** `signedOut`, a missing snapshot or an unknown state shows
  "Sign in to see today's habits" and **Open Perseveo**. `noHabits` shows
  "No habits today" and **Open Perseveo**. Both open `perseveo://open`.
  If there is no quote, the quote widget shows **Open Perseveo**. If the
  snapshot's `date` is before today, every habit is shown as not done.
- **Refresh.** The app pushes (`HomeWidget.updateWidget` with the receiver
  names in `widget_constants.dart`). At local midnight, every `onUpdate`
  re-arms home_widget's `HomeWidgetScheduler` for the next seven midnights
  plus 5 s. The alarms are exact when `SCHEDULE_EXACT_ALARM` is granted,
  inexact otherwise. `HomeWidgetScheduledUpdateReceiver` is declared in the
  manifest and re-arms them after a reboot or an app update.
  `updatePeriodMillis` (6 h) is only a safety net.
- **Look and sizes.** Day and night palettes come from the app's colours
  (`WidgetColors` in `WidgetCommon.kt` and `res/values{,-night}/widget_colors.xml`).
  Both widgets resize freely from 110 dp, through Responsive sizes:
  small / medium / large for the habits widget (default 3×3 cells; the
  small size folds the emoji into the name) and small / wide / large for
  the quote widget (default 3×2 cells; the text grows with the size).
- **Gallery.** Each widget has a label and a description. Android 12+ shows
  the XML `previewLayout`s (`res/layout/widget_*_preview.xml`). Older
  launchers show the vector `previewImage`s. On Android 15+ Glance also
  registers generated previews (`providePreview`, sample data only).

To try them, run `flutter run` on a device or emulator. Long-press the home
screen, open **Widgets**, then **Perseveo**, and drag *Today's habits* or
*Daily quote* onto it. Sign in and add a habit to fill the list.

**Verification status (2026-10-18).** `flutter build apk --debug` succeeds.
On the API 37 `Pixel_10` emulator (x86_64, Intel Mac), both widgets appear
in the picker with their previews and descriptions and render a sample
snapshot (light theme), as the screenshots in
[docs/screenshots/android-widgets/](docs/screenshots/android-widgets/) show.
A row tap fires Glance's invisible trampoline and the broadcast to
`HomeWidgetBackgroundReceiver` from the app's uid without opening the app,
and the headless Flutter engine starts. The emulator, however, was too
overloaded (system ANRs) for the debug-mode Dart callback to finish before
Android froze the process. **The full check-off round trip (row redraws as
done) is therefore not yet confirmed on a device.** The dark theme was not
screenshotted either. Re-check both on a real phone or a faster emulator.

### iOS widgets

> [!WARNING]
> **The iOS widget extension has NOT been built or tested (no Xcode on the
> development machine); expect to fix build issues on first Xcode build.** It
> was merged unverified by user decision. Only `plutil -lint`, a script check
> of `project.pbxproj` (unique IDs, no dangling references, embedding,
> xcconfigs) and a manual read of the Swift code were done.

The WidgetKit extension is the `HabitQuestWidgets` target in
`ios/Runner.xcodeproj` (sources in `ios/HabitQuestWidgets/`, bundle id
`ro.csm.perseveo.widgets`, deployment target iOS 15.0 like the app). It is
embedded in Runner and shares the App Group `group.ro.csm.perseveo`
(`HabitQuestWidgets.entitlements` and `Runner/Runner.entitlements`). It only
reads `hq_widget_snapshot` and `hq_widget_worksplit_v1`; it never writes to
the group.

| Widget (`kind`) | Sizes | Shows | Tap |
|---|---|---|---|
| Today's habits (`TodayHabitsWidget`) | small, medium, large | today's due habits (emoji, name, check button), done/total; "+N more" when they do not fit | check button: check-off (see below); elsewhere: `perseveo://open` |
| Daily quote (`DailyQuoteWidget`) | small, medium; Lock Screen rectangular and inline (iOS 16+) | today's quote and attribution | `perseveo://quotes` |
| Work split (`WorkSplitWidget`) | Today: small, medium, Lock Screen rectangular; Week: medium, large; Month: large | project time blocks and goal deadlines (reads `hq_widget_worksplit_v1`) | a session (medium/large): `perseveo://projects/<id>`; a day, a column or elsewhere: `perseveo://calendar/work-split?date=…` |

**Work split widget (iOS).** Sources: `WorkSplitSnapshot.swift` (model,
dates, timeline) and `WorkSplitWidget.swift` (configuration and views).

- **Choosing the display.** On **iOS 17+** the widget's **Edit Widget**
  menu has a *Display* picker (Today, Week, Month; default Today), an
  AppIntent configuration (`WorkSplitConfigurationIntent`). The choice is
  per widget, but the size decides what fits: small and Lock Screen always
  show Today, medium shows Today or Week (Month → Week), large shows Week or
  Month (Today → Week). On **iOS 15–16** (the deployment target is iOS 15,
  and AppIntent configurations need iOS 17) the same kind is a static widget:
  Today in small/medium (and on the Lock Screen from iOS 16), Month in large.
  The extension's `@main` (`HabitQuestWidgetsMain`) picks one of two widget
  bundles at run time, because a `WidgetBundle` only supports
  `if #available` without `else`; both bundles use the kind
  `WorkSplitWidget`, so the app's reload reaches either.
- **Today:** time, label, project colour bar and an attended tick; the
  current block is highlighted and past ones dimmed; a deadline line
  (flag, first goal, "+N"); "+N more" from `sessionCount`; empty state
  "No time blocks today".
- **Week:** 7 Monday-first columns with blocks placed by wall-clock minutes
  (08:00–18:00, widened to the week's sessions), today highlighted, a flag
  on days with deadlines, "+N" for capped days; large adds an hour axis.
- **Month:** the Monday-first grid, up to 3 dots per day in project colours
  plus "+N", today highlighted, a coral flag on deadline days (outlined
  when they are all done).
- **States:** no snapshot or `signedOut`: "Open Perseveo · Sign in to see
  your work split" (opens `perseveo://open`). A needed day outside
  `rangeStart…rangeEnd` (the app has not run for over a month): "Open
  Perseveo" too, never an empty calendar.
- **Refresh:** entries now, at each start/end of today's listed sessions
  (Today display) and at the next local midnight; the device's local date
  picks the day. The app reloads the kind when it rewrites the snapshot.
- **Look:** the app palette (cream/ink backgrounds, grape, coral deadlines,
  mint ticks) in light and dark.
- **Build status:** like the rest of the extension, **not built with Xcode
  yet** (no Xcode on the development machine). The Swift was type-checked
  with `swiftc -typecheck` against the macOS SDK (small UIKit shims, the
  lock-screen family swapped for a macOS one), and the snapshot/date logic
  was run against the contract's JSON. Check on first Xcode build.

- **Check-off, iOS 17+:** the button runs `HabitToggleIntent`
  (`ios/Runner/HabitToggleIntent.swift`, a member of both Runner and the
  extension), which calls `HomeWidgetBackgroundWorker.run` with the habit's
  `toggleUri`. home_widget runs the Dart background callback, which queues the
  check-off and reloads the widgets, so the row updates without opening the
  app. `AppDelegate` registers the plugins for that headless engine
  (`HomeWidgetBackgroundWorker.setPluginRegistrantCallback`).
- **Check-off, iOS 15–16:** the button is a `Link` to
  `perseveo://widget/toggle?habitId=…`, which opens the app and toggles the
  habit there. Small widgets allow only one tap target below iOS 17, so a tap
  there opens the app.
- **States:** `signedOut` (or no snapshot yet) and `noHabits` show an
  "Open Perseveo" prompt that opens the app; the quote widget shows the same
  prompt while there is no quote.
- **Refresh:** each timeline has an entry now and one at the next local
  midnight (a snapshot from an earlier day is shown with every habit not
  done); the app reloads both kinds whenever it rewrites the snapshot.
- **Appearance:** system colours, so light and dark both work; habit colours
  come from the snapshot.
- **Plugins in the extension:** the `HabitQuestWidgets` target links the
  `FlutterGeneratedPluginSwiftPackage` Swift package (as Runner does), which
  provides the `home_widget` module the shared intent imports. The extension's
  xcconfigs (`ios/HabitQuestWidgets/Config/`) include Flutter's settings, so
  its version matches the app's.

To try them: run the app on an iOS 17+ simulator, sign in, go to the Home
Screen, long-press → Edit → Add Widget → Perseveo, and add the widgets. For
Work split, long-press the placed widget → Edit Widget → Display.

**Apple Developer portal (for a device or TestFlight build; the simulator
needs none of this):**

1. Identifiers → App Groups: register `group.ro.csm.perseveo` (if it is
   not there yet).
2. Identifiers → App IDs: enable App Groups on `ro.csm.perseveo` and
   assign the group (the App ID already has Sign in with Apple).
3. Register a new App ID `ro.csm.perseveo.widgets` with the App Groups
   capability and the same group.
4. Provisioning: with automatic signing (team `9QMS59N2BZ`) Xcode creates the
   profiles once both App IDs exist. With manual signing, create a
   development and an App Store profile for `ro.csm.perseveo.widgets` too,
   and regenerate the app's profiles after adding the App Group.

## Admin web console

A Flutter web app in [`admin/`](admin/README.md) for the admins: manage the
quotes (list, search, date filter, create/edit/reschedule, unschedule,
delete, love counts, gaps in the coming weeks) and a stats dashboard with
aggregated usage (sign-ups, DAU/WAU, habits, completions, XP and streak
distributions, quote loves, most-loved quotes).

**Why a separate app.** `admin/` has its own `pubspec.yaml`, so its code and
dependencies can never end up in the iOS/Android bundle (a second entry point
in `lib/` would still be compiled into, and shipped with, the mobile app's
package), and the mobile app's plugins (Hive, AdMob, notifications, …) are
not pulled into the web console. It is small and talks to the backend only
over HTTP, so it does not need the app's code; the Supabase URL and anon key
are copied from `lib/core/config/env.dart` (keep them in sync). The root
`analysis_options.yaml` excludes `admin/**`, so `flutter analyze` at the root
covers the mobile app only; analyse and test the console from inside
`admin/`.

**Access.** Same Supabase auth as the app (`auth-login`). Only admins get in:
the service role, or a user whose email is in the `QUOTE_ADMINS` function
secret (one check, `supabase/functions/_shared/admin.ts`, also used by
`POST`/`PUT /quotes`). Everyone else sees "Not authorised". The console only
ever holds the public anon key and the admin's own access token; everything
privileged goes through the `admin-quotes` and `admin-stats` Edge Functions,
which check the admin on the server ([API](supabase/API.md#admin)).

```sh
cd admin
flutter pub get
flutter run -d chrome --dart-define=ADMIN_DEMO=true   # fake data, no backend
flutter run -d chrome                                 # live project
flutter analyze && flutter test
flutter build web --release                           # → admin/build/web
```

**Deploy status.** The backend is **live** on the project
`fwikodmrfoorbstmkedx` since **2026-11-14**: migration
`20261017120000_admin_functions.sql` applied, `admin-quotes` and
`admin-stats` deployed with `--no-verify-jwt`, and the admins set in the
`QUOTE_ADMINS` function secret (the secret is the only admin list; change it
with `supabase secrets set QUOTE_ADMINS=<emails>`, comma separated, no
redeploy needed). Smoke-tested on that day: both functions answer 401 with no
token and 403 for a signed-in non-admin; `GET /quotes` (anonymous) and
`/habits` (401 without a token) still answer. Run the console locally
against live with `cd admin && flutter run -d chrome` and sign in as an
admin. **Hosting** `admin/build/web` on a static host is still in the
backlog. Details in [admin/README.md](admin/README.md).

**Admin stats v2 (Projects): live since 2026-11-18.** Migration
`20261114130000_admin_stats_projects.sql` replaces `admin_stats` so the XP
totals and distributions include the project XP ledger (`state.projects`)
and adds Projects usage counts (projects, targets done, plan tasks done,
sessions attended). It reads the Projects tables, so it was applied right
after the Projects migration `20261114120000_projects.sql`, and
`admin-stats` was redeployed (see [Backend](#backend-supabase) "Deploy
status").

## Sign in with Google & Apple

The login/register screen shows **Continue with Google** and **Sign in with
Apple** above the email form (with an "or" divider). The native SDK
(`google_sign_in`, `sign_in_with_apple`) returns an **ID token**; the app
sends it to the `auth-oauth` Edge Function, which calls
`supabase.auth.signInWithIdToken` and returns the usual session (contract in
[supabase/API.md](supabase/API.md#auth-oauth)). The app never talks to
Supabase Auth directly. After that it behaves exactly like an email login
(stored session, refresh, sync ownership, redirect to `/habits`). A first
sign-in creates the account; the signup trigger fills the profile's display
name from the provider's name when it has one. On the Profile screen these
accounts show "Google" / "Apple" as the sign-in method and have no Change
password.

**Until you configure it, the buttons are hidden** (debug builds show a small
"not configured" hint under the form). Exception: on iOS/macOS the Apple
button always shows (native flow), but it answers "Apple sign-in isn't set up
yet" until Apple is enabled in Supabase.

| Platform | Google | Apple |
|---|---|---|
| iOS / macOS | native, iOS client ID | native (bundle ID) |
| Android | native (Credential Manager), web client ID as `serverClientId` | Apple's web flow, only if `appleServiceId` + `appleRedirectUri` are set |
| Web | Google's own rendered button, web client ID | Apple's JS popup, only if `appleServiceId` + `appleRedirectUri` are set |

Code: `lib/features/auth/oauth/` (`OAuthSignIn` interface,
`PlatformOAuthSignIn`, `FakeOAuthSignIn` for tests, `OAuthConfig`, brand
buttons), `AuthController.signInWithGoogle/signInWithApple`. Apple gets a
fresh random nonce per sign-in: its SHA-256 goes to Apple (and into the
token), the raw value goes to the server, which Supabase hashes to compare.

### 1. Google Cloud: OAuth clients

In the [Google Cloud console](https://console.cloud.google.com/) (one
project for the app):

1. **APIs & Services → OAuth consent screen** (Google Auth Platform →
   Branding / Audience): app name "Perseveo", support email, logo,
   authorized domain `supabase.co` (plus your web domain), the scopes
   `openid`, `email`, `profile`. Publish it (or add test users while in
   Testing).
2. **Credentials → Create credentials → OAuth client ID**, three times:
   - **iOS**: bundle ID `ro.csm.perseveo`. Gives the *iOS client
     ID* (`1234-abcd.apps.googleusercontent.com`) and its reversed form
     `com.googleusercontent.apps.1234-abcd` (shown as "iOS URL scheme").
   - **Android**: package name `ro.csm.perseveo` and the
     **SHA-1** of the signing certificate. Get it with
     `cd android && ./gradlew signingReport` (the `debug` variant for
     development) or
     `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`.
     Add one Android client per certificate (debug, your upload/release key,
     and the Play App Signing key from the Play Console). The app never
     uses this client's ID directly: Google matches package + SHA-1.

     **Shared debug key:** Android debug builds are signed with
     `android/app/debug.keystore`, committed to the repo with the standard
     debug credentials (store/key password `android`, alias
     `androiddebugkey`). Its SHA-1
     `AD:5E:BC:8D:E9:39:A3:4F:6E:59:AD:8F:FB:ED:FF:E0:F9:6A:FF:93` is
     registered in the Google Cloud Android OAuth client, so Google sign-in
     works in debug builds from any machine. It is a debug-only key: release
     builds must use their own (upload/release) key, which is never committed.
   - **Web application**: gives the *web client ID* and a **client
     secret**. Authorized JavaScript origins: your web app's origin(s), e.g.
     `http://localhost:5000` for `flutter run -d chrome --web-port 5000`.
     Authorized redirect URI:
     `https://fwikodmrfoorbstmkedx.supabase.co/auth/v1/callback`.

### 2. Apple Developer: App ID, Services ID, key

Needs a **paid Apple Developer Program** membership (team `9QMS59N2BZ` is
set in the Xcode project).

1. **Certificates, Identifiers & Profiles → Identifiers → App IDs**:
   `ro.csm.perseveo`, enable the **Sign in with Apple**
   capability. The app already ships `ios/Runner/Runner.entitlements`
   (`com.apple.developer.applesignin = Default`, wired via
   `CODE_SIGN_ENTITLEMENTS`); Xcode's automatic signing then picks a profile
   with the capability.
2. Only for Android / web (Apple's web flow): **Identifiers → Services
   IDs**, e.g. `ro.csm.perseveo.signin`; enable Sign in with Apple, primary
   App ID `ro.csm.perseveo`, domain = your web domain, and a
   **Return URL**. On web the return URL is your site (the JS popup posts back
   to it). On Android it must be an HTTPS endpoint that redirects to
   `intent://callback?<the posted params>#Intent;package=ro.csm.perseveo;scheme=signinwithapple;end`
   (see the `sign_in_with_apple` package docs; the Android callback activity
   is already in `AndroidManifest.xml`). Without it, leave the Apple button
   hidden on Android.
3. **Keys → +**: enable Sign in with Apple (primary App ID as above),
   download the `.p8` once, and note the **Key ID** and your **Team ID**
   (top right of the portal). Supabase uses them to generate the client
   secret (a JWT, valid at most 6 months: regenerate it before it expires).

### 3. Supabase dashboard → Authentication → Sign In / Providers

- **Google**: enable; *Client ID* = the **web client ID**, *Client Secret* =
  the web client's secret. **Authorized Client IDs**: add the **iOS client
  ID** and the **web client ID** (comma separated; plus any Android client
  IDs if you ever make tokens for them). Leave "Skip nonce check" off.
- **Apple**: enable; *Client IDs* = the bundle ID
  `ro.csm.perseveo` (native iOS tokens) and, if used, the Services
  ID `ro.csm.perseveo.signin` (web flow tokens), comma separated; *Secret
  Key* = the client secret generated from the Team ID, Key ID and `.p8`
  (the dashboard has a generator).

Until a provider is enabled, `auth-oauth` answers `400 provider_disabled`
and the app says "Google sign-in isn't set up yet (it's turned off on the
quest server)".

### 4. Values to put in the app

| Value | Where |
|---|---|
| iOS client ID | `googleIosClientId` in `lib/core/config/env.dart` (or `--dart-define=GOOGLE_IOS_CLIENT_ID=...`) |
| Reversed iOS client ID | `ios/Runner/Info.plist` → `CFBundleURLSchemes`: replace `com.googleusercontent.apps.REPLACE-WITH-IOS-CLIENT-ID`. Required: Google Sign-In on iOS returns through this URL scheme and refuses to start without it |
| Web client ID | `googleWebClientId` in `env.dart` (or `GOOGLE_WEB_CLIENT_ID`). Used on web and as the Android `serverClientId`, so Android ID tokens have the web client as their audience |
| Android SHA-1(s) | Google Cloud only (Android OAuth client), nothing in the app |
| Apple Services ID + return URL | `appleServiceId` / `appleRedirectUri` in `env.dart` (or `APPLE_SERVICE_ID` / `APPLE_REDIRECT_URI`): Android/web only |
| Web client secret, Apple Team ID / Key ID / `.p8` | Supabase dashboard only. **Never** in the app |

Example run without editing files:

```sh
flutter run \
  --dart-define=GOOGLE_IOS_CLIENT_ID=1234-ios.apps.googleusercontent.com \
  --dart-define=GOOGLE_WEB_CLIENT_ID=1234-web.apps.googleusercontent.com
```

(The Info.plist URL scheme still has to be edited for iOS.)

### Troubleshooting: Google sign-in fails only in release / store builds

The client IDs are compiled constants (the same in debug and release) and
R8 keeps what Credential Manager needs, so a release-only failure is almost
always **the signing certificate**: Google matches *package + SHA-1* against
the Android OAuth clients in the Google Cloud project that owns the web
client (`900722726819`). Each certificate needs its own Android client for
`ro.csm.perseveo`:

| Build | Signed with | SHA-1 |
|---|---|---|
| `flutter run` (debug), local `flutter build apk/appbundle --release` **without** `android/key.properties` | shared debug key `android/app/debug.keystore` | `AD:5E:BC:8D:E9:39:A3:4F:6E:59:AD:8F:FB:ED:FF:E0:F9:6A:FF:93` (registered) |
| local release build **with** `android/key.properties`, CI artifacts | upload key | `keytool -list -v -keystore <upload .jks> -alias <alias>` |
| installed from Google Play (any track) | Play app-signing key | Play Console → *Test and release → App integrity → App signing* |
| Play *Internal app sharing* link | internal-sharing key | same page, *Internal app sharing* certificate |

Symptoms in the app (and in `adb logcat -s flutter`, line
`GoogleSignIn failed: ...`): "Google sign-in isn't set up correctly for this
app (canceled: [16] Account reauth failed.)", `[10] Developer error`,
`[28444] Developer console is not set up correctly`, or
`No credential available`. Check which certificate an APK carries with
`apksigner verify --print-certs <apk>` (build-tools), or for a Play install
`adb shell pm path ro.csm.perseveo`, `adb pull` the base APK and run the
same. Note: a local release build without `key.properties` silently falls
back to the debug key; such an AAB cannot be uploaded to Play.

**R8 / minification was checked and is not the cause** (Dec 2026, google_sign_in_android
7.2.11, androidx.credentials 1.6.0, googleid 1.2.0), so no app-level
`proguard-rules.pro` is needed:

- credentials-play-services-auth ships its own consumer rule
  (`-if class androidx.credentials.CredentialManager` /
  `-keep class androidx.credentials.playservices.CredentialProviderPlayServicesImpl { *; }`).
  In `build/app/outputs/mapping/release/mapping.txt` that class keeps its name
  and its `<init>(Context)`. `HiddenActivity` and
  `IdentityCredentialApiHiddenActivity` keep their names, and the merged
  manifest has `CredentialProviderMetadataHolder` →
  `CREDENTIAL_PROVIDER_KEY` pointing at the kept class (the only by-name
  lookup, `Class.forName` in `CredentialProviderFactory`).
- On Android 14+ (API 34+) Google ID requests use the framework
  `CredentialProviderFrameworkImpl`, which does no reflection.
- The plugin and the Play Services provider use googleid classes through
  compile-time references (`instanceof GetSignInWithGoogleOption`,
  `GoogleIdTokenCredential.createFrom`, the `TYPE_GOOGLE_ID_TOKEN_CREDENTIAL`
  string constant), so renaming them is safe.
- `INTERNET` is declared only in the debug manifest, but the plugins merge it
  into release (`aapt2 dump permissions <apk>`).

If the app shows an error code for a Play build, the code is GMS's verdict on
*package + signing SHA-1 + client project*, not on the build's code.

## Sync

Perseveo is **offline-first**: hive_ce on the device is the source of
truth, the UI only ever reads and writes hive, and it never waits for the
network. When signed in and online, changes are exchanged with the Supabase
Edge Functions in the background.

What syncs: habits (with their optional `goalId`), check-ins, the game
state, and the **Projects** records (projects, goals, plan tasks, time
blocks, consistent actions, session marks and, since Release A, **focus
sessions**, **session overrides** and **goal profiles**, and the bad-day
kit's **plan prompts**; see docs/PROJECTS.md and supabase/API.md
"Projects"). Projects follow exactly the same rules as habits below.
**Plan prompts** (backend live since 2026-12-25: migration
`20261216120000_plan_prompts.sql`, function `plan-prompts`, updated
`account-delete`; see [Backend](#backend-supabase) "Deploy status") are the
bad-day kit's facts: a prompt shown, the check-in answer, a fresh start
taken. Their id is derived from the fact (UUID v5 of its key), so the same
fact seen on two devices is one record and merging devices is a union: a
prompt seen on either device counts as seen, and the latest fresh start
applies everywhere. Deploy the backend before (or with) the app release
that contains it. If the app meets a backend without the function (`404`),
the rest still syncs and the plan prompts wait in the queue without an
error until it exists; older app versions do not call it. **The Release A backend is live since
2026-12-01** (`habits.goal_id`, the `focus_sessions`, `session_overrides`
and `goal_profiles` tables, the new `focus-sessions`, `session-overrides`
and `goal-profiles` functions, and the updated `habits` and
`account-delete`; see [Backend](#backend-supabase) "Deploy status"). The first Projects backend (targets)
went live on `fwikodmrfoorbstmkedx` on **2026-11-18**; the goals / time
blocks rework (migration `20261127120000_goals_time_blocks.sql`, functions
`goals` and `time-blocks`, new `consistent-actions`) is **live since
2026-11-27** and the old `targets` function is deleted (see
[Backend](#backend-supabase) "Deploy status").

### Local model

- `Habit`, check-ins (`CheckIn`, one record per habit per day) and the
  `GameState` carry an `updatedAt` (UTC) stamped by every local write
  (create, edit, archive, delete, check-in toggle, XP change). Stamps are
  strictly increasing per entity even if the clock goes backwards.
- **Tombstones**: deleting a habit stores it with `deletedAt` instead of
  removing it. Repositories hide tombstoned habits (and their check-ins)
  from every read, so the UI, recurrence, streaks, the game and reminders
  never see them. Un-checking keeps the check-in record with
  `completed: false` so the un-check syncs too.
- **Projects** records (`Project`, `Goal`, `PlanTask`, `TimeBlock`,
  `ConsistentAction`, `SessionMark`, `FocusSession`, `SessionOverride`,
  `GoalProfile`, `PlanPrompt`) carry the same `updatedAt` / `deletedAt`. Deleting a project, goal, task, time block or consistent
  action tombstones it **and its children** (the server does not cascade soft deletes); un-marking a
  session keeps the mark with `attended: false`.
- **Upgrading**: data written by the previous version is still readable.
  Habits without `updatedAt` default to their `createdAt`; the old boolean
  check-ins are migrated once, on first launch, to records stamped with the
  migration time. Projects data written before the goals / time blocks
  rework (`project_targets`, `project_actions`) is converted once on launch
  (`migrateHiveProjectsStorage`, docs/PROJECTS.md "Local data migration"),
  including the pending sync queue entries; the Projects pull cursors are
  reset so the next sync is a full pull of the renamed resources. The
  bad-day kit's device-only box (`bad_day_kit`) is copied once into plan
  prompt records on launch (`BadDayStore.migrateLegacy`, idempotent), so
  prompts already seen are not shown again.

### Sync queue

Every local write of the repositories is recorded in a persistent hive box
(`sync_queue`) as *"this entity changed"*, coalesced per entity (one entry
per habit, per check-in, per projects record, per session mark (keyed
`actionId|yyyy-MM-dd`), and one for the game state). The push always sends
the entity's **current** local record, so the latest local change wins. The
queue survives restarts. Data applied from the server is never queued.

### When it syncs

`SyncController` (started by `SyncBootstrap` in `main.dart`) syncs on: app
start when signed in, login, regaining connectivity (connectivity_plus plus a
cheap reachability probe of `{SUPABASE_URL}/auth/v1/health`; the probe is
skipped on web), app resume, local changes (debounced 3 s), and the manual
**Sync now** (tap the ☁️ indicator in the Today header; the Quest tab's
Sync now card went with the game UI).
It never syncs while signed out. Network/server errors retry with
exponential backoff (5 s doubling up to 5 min); a `429 rate_limited` also
holds the automatic triggers (local changes, connectivity, resume) until
the backoff retry, only **Sync now** overrides it; a `401` is first handled by
the authenticated transport (token refresh + retry), and if the session is
really gone the controller stops and the auth gate takes over.

The badge shows ☁️ synced, 🔄 syncing, 📴 offline (with the number of
waiting changes) or ⚠️ error; the tooltip and the Quest card show the last
sync time.

### One sync run (`SyncEngine`)

1. **Push** parents before children, because the server rejects a child
   whose parent it does not know (`409 habit_not_found` /
   `parent_not_found`; a tombstoned parent counts): habits → check-ins,
   then projects → goals and time blocks → plan tasks, consistent
   actions, session marks, focus sessions, session overrides and goal
   profiles → plan prompts (which may reference a project or a goal).
   Through the batch endpoints (≤ 500 per call).
   An entry is dropped once the server acknowledges it, whether it was
   applied or refused because the server has something newer (the pull
   brings that). If a batch is refused for a validation reason, its items
   are retried one by one (the server writes nothing from a batch with an
   invalid item): the offending entity stays queued with its error (shown
   as "N changes couldn't sync") and **never blocks the rest**. In that
   per-item path, tombstones go out as `DELETE …?updatedAt=<local
   updatedAt>` (always sent, so LWW uses the client's time), and a `404
   not_found` counts as acknowledged (the server never had the row). A
   child whose parent was refused fails with `parent_not_found` and stays
   queued with it; it goes out once the parent does.
2. **Pull** deltas `since` the stored cursors (the `serverTime` of the
   previous pull; stored per user, separately for habits, check-ins and
   each of the five Projects functions;
   the server sets it 5 s in the past, so rows can come back again and an
   equal `updatedAt` is a no-op) and
   merge with **last-write-wins** on `updatedAt`: a remote item replaces
   the local one only if it is strictly newer; on a tie the local copy is
   kept. Remote data is applied through `HabitService.applyRemote`, a
   repository-level path that only refreshes the UI: it emits **no
   completion events** (so no XP), and only habits that actually changed
   are rescheduled for reminders. Projects records of all five kinds are
   pulled (parents first) and applied in one
   `ProjectService.applyRemote(ProjectRecords(...))`: no XP-awarding
   events, but every changed record (session marks included) is announced
   on `ProjectService.remoteChanges`, which refreshes the Projects screens
   and the calendar (through `projectsDataProvider`) and reschedules the
   project notifications. Records the app cannot read (e.g. a newer
   schema) are skipped. The server does not check that time blocks
   overlap, so data merged from two offline devices may contain a clash; the
   app shows it and only blocks *new* local saves that clash.
3. **Game state**: GET, merge (below), PUT back if the merged state differs
   from the server's copy. The check-ins and projects records pulled in
   step 2 are passed to `GameEngine.reconcileSynced(appliedCheckIns: …,
   appliedProjects: …)`.

### How XP stays consistent

XP was already never a free-running counter: the game engine keeps a
**ledger** of grants keyed by what earned them (`habitId|date` for a
check-in, `date` for a Perfect Day; projects: `task:<id>`,
`session:<timeBlockId>|<date>`, `target:<goalId>` (legacy prefix), stored
in `state.projects`) and
XP is the sum of the ledgers. A key
can only be granted once, which is what makes toggling a check-in on/off/on
net zero. Sync builds on that:

- The game state is **merged, not overwritten**: ledgers are unioned by key
  (a key on both sides is counted once), achievements are unioned keeping
  the earliest unlock time, and best streak / max level take the maximum.
- The merged ledger is then **reconciled** against the merged check-ins:
  grants whose check-in is no longer done (un-checked or deleted on another
  device, decided by check-in LWW) are dropped; a pulled check-in that holds
  no grant on either side yet gets its base grant under the same key (so a
  later merge cannot double it); Perfect Days of the touched days are
  re-evaluated.
- **Projects** follow the same model, derived from the synced project
  records (`GameEngine.reconcileSynced(appliedProjects: …)`): a grant whose
  plan task / goal / session mark is known on this device but is no
  longer done / attended (or was deleted) is dropped; a pulled record that
  is done / attended but holds no grant on either side gets the base grant
  under the same key. Grants for records this device has not pulled yet are
  kept (trusted until the record arrives), so a device that has not synced
  projects yet never wipes another device's project XP. Project XP is only
  ever awarded from local user actions (`ProjectService.changes` and
  `attendanceEvents`), never from `applyRemote`.
- All of this happens **silently**: remote awards, level-ups and
  achievements never fire celebration events; the profile is simply
  re-derived from the merged state.

So: a check-in made offline on device A and pulled by device B gives no
extra XP on B; toggling across devices cannot farm XP; and two devices
awarding different days both keep their XP. These scenarios are covered by
`test/features/sync/sync_engine_test.dart`; the projects reconciliation by
`test/features/game/project_xp_test.dart`, and the end-to-end projects sync
(a plan task done on A gives B its XP once, without a celebration) by
`test/features/sync/projects_sync_test.dart`.

The game state stays a single opaque JSON object on the server
(`game_state.state`), so the projects ledger needs **no server schema
change**. The admin stats (`admin_stats` v2, migration
`20261114130000_admin_stats_projects.sql`) sum all three ledgers
(`checkIns` + `perfectDays` + `projects`) for the XP distribution and also
report the project XP alone (live since 2026-11-18).

### Mapping notes

The contract's Habit has no `startDate` (the start of "every N days"
schedules). It travels inside the opaque `schedule` object as
`schedule.startDate = "yyyy-MM-dd"`; on pull, a missing or malformed value
falls back to the date of `createdAt`.

### Account switching

Local data is tied to the user id that first synced it (`sync_meta` box):

- **First login** on a device whose data was never synced (e.g. created with
  the previous, offline-only version): the data is adopted by that account
  and uploaded (merged with whatever the account already has).
- **Same user** logging in again: nothing special; local data and the queue
  are kept.
- **A different user** signs in: the previous user's local habits,
  check-ins, projects records, game state, queue and cursors are **wiped**
  (projects through `ProjectService.clearLocalData()`, announced as
  deletions so their notifications are cancelled) before anything is
  synced, then the new user's data is pulled. The previous account's data is
  never uploaded into the new one.

### Known limitations

- Changes the previous user had not synced yet are lost when a *different*
  account signs in on the same device (they cannot be uploaded without that
  user's session). Sync before handing the device over.
- Last-write-wins is per entity, not per field: two devices editing
  different fields of the same habit (or project record) offline keep only
  the later edit.
- If one device edits a project child (e.g. a goal) after another device
  deleted its project, the edited child comes back on the server but stays
  hidden under its deleted parent.
- If one device edits a habit after another deleted it, the newer edit wins
  and the habit comes back, but check-ins removed with the deletion on the
  deleting device are not restored there.
- Conflict resolution trusts device clocks (`updatedAt` is set by the
  client, as in the API contract); a device with a clock far in the future
  wins conflicts.
- Tombstones are kept locally and on the server indefinitely (no purge yet).
- On web, reachability relies on the browser's online state; an unreachable
  backend shows up as "offline" after the first failed request.
- Tested against `FakeHabitQuestApi` (unit tests). Projects sync was also
  run end to end against the **local** Supabase stack with
  `test/e2e/projects_sync_e2e_test.dart` (skipped unless `HQ_E2E_URL`,
  `HQ_E2E_ANON_KEY` and `HQ_E2E_SERVICE_KEY` are set; the header explains
  how, local keys only). The Projects backend (with the goals / time blocks
  rework) is live; a signed-in sync of the rework from a device against the
  live project is still to be checked.

## Architecture overview

```
lib/
  main.dart, app.dart     bootstrap (Hive, ProviderScope overrides), MaterialApp.router
  core/                   router (go_router + bottom-nav shell), theme, date utils,
                          shared widgets (MessageView for empty/error states)
  data/                   models (Habit, HabitSchedule, CompletionLog) and repositories
                          (HiveHabitRepository for the app, InMemoryHabitRepository for tests)
    remote/               Edge Function client: DTOs, AuthApi / HabitQuestApi / AccountApi /
                          QuotesApi (HTTP + fakes)
    sync/                 SyncQueue (pending changes), SyncMeta (owner, cursors), StringStore
  domain/                 pure Dart: recurrence, streaks, HabitService, Riverpod providers
  features/
    today/                Today tab (home): quote, next block, tasks due, today's habits
    habits/               All habits list (/habits) + create/edit form
    habit_details/        details screen
    calendar/             Week tab (/week): work split week + month grid
    projects/             Projects tab, project/goal screens, time blocks, sessions,
                          missed-block sheet, bad-day kit (docs/PROJECTS.md)
    projects/notifications/  Projects notifications: planner, controller, toggles
    focus/                focus timer: FocusSession, FocusService, /focus (docs/FOCUS.md)
    onboarding/           guided setup /welcome, GoalProfile, draft store
    goal_habits/          habits linked to goals: grouping, archiver, migration
    export/               Export my plan (JSON + Markdown, docs/EXPORT.md)
    entitlements/         Entitlements (free plan: ads on, AI off)
    ads/                  AdMob banners, consent (UMP + ATT), AdSlot
    quotes/               Quotes + Saved quotes screens, quote providers and the
                          quotes_cache device cache, the Today quote card
    profile/              Profile (account, logout, delete account)
    auth/                 login/register screen, splash, AuthController (session,
                          refresh), SessionStore (flutter_secure_storage)
    game/                 game engine (XP ledger, levels, achievements); UI hidden
    notifications/        reminder planning, notification taps + mobile / web / no-op schedulers
    settings/             Settings screen (notification toggles, exact alarms, Your data)
    widgets_bridge/       home-screen widget snapshot + links (docs/WIDGETS.md)
    sync/                 SyncEngine (push / pull / merge), SyncController (triggers,
                          backoff, status), connectivity, sync indicator
```

How data flows:

```
 Screens ──toggleCompletion / create / update──► HabitService ──► HabitRepository (hive_ce)
    ▲                                              │  completionEvents / habitChanges
    │ watch habitsProvider / completionsProvider   ├──────────► GameEngine ──► GameRepository (hive_ce)
    │ (streams from the repository)                │               │ stateChanges / events
    └──────────────────────────────────────────────┘               ▼
                                         gameProfileProvider, gameEventsProvider
                                         (no UI reads them in Release A)
                                   habitChanges ─► NotificationsController ─► scheduler

 Project screens / wizard ──► ProjectService ──► ProjectRepository (hive_ce)
 Focus screen ──────────────► FocusService ───┘   │ changes / remoteChanges
                                                  ├─► ProjectNotificationsController ─► scheduler
                                                  ├─► WidgetBridge (snapshots)
                                                  └─► GameEngine (XP ledger)
```

- **State**: Riverpod 3. The repository exposes streams of habits and
  check-ins. Derived providers (due today, streaks, Perfect Days) recompute
  from them, so every screen refreshes after a mutation.
- **Mutations** all go through `HabitService`. It persists the change, then
  emits a `CompletionEvent` or `HabitChangeEvent`.
- **Game engine**: pure Dart. It subscribes to those events, keeps its own
  persisted state (XP ledger, achievements, stats) and publishes profile
  updates and celebration events.
- **Navigation**: go_router with a `StatefulShellRoute` for the three tabs
  (Today `/today`, Week `/week`, Projects `/projects`). `/habits`,
  `/habits/new`, `/habits/:id`, `/habits/:id/edit`, `/focus`, `/welcome`
  and `/profile` are full-screen routes pushed above the bottom bar, so the
  back button returns to the screen you came from. `/calendar` redirects to
  `/week`, `/quest` and `/quote` to `/today`.
- **Notifications** live behind a `NotificationScheduler` interface, with
  mobile, web, no-op and fake (test) implementations.

More detail: [ARCHITECTURE.md](ARCHITECTURE.md),
[lib/features/game/README.md](lib/features/game/README.md) and
[lib/features/notifications/README.md](lib/features/notifications/README.md).

## Tests

`flutter test` runs unit tests (recurrence, streaks, the service, game rules
and engine, reminder planning), widget tests for every screen, and end-to-end
flow tests in `test/flows/` (check-in flows across screens and the game
engine).

Release A features have their own folders: `test/features/today/`,
`test/features/focus/` (rules, model, `FocusService` with a fake clock and
`FakeNotificationScheduler`, the screen), `test/features/onboarding/`
(goal profile, block proposal, the wizard), `test/features/export/`, the
missed-block sheet, session overrides and the bad-day kit
(`bad_day_test.dart`: triggers with a fixed clock and the block rewrite;
`bad_day_sheets_test.dart`: the sheets) in `test/features/projects/`, and
the goal habits in `test/features/goal_habits/`. Features under a flag are
tested with `featureFlagsProvider` overridden.

Projects XP is tested in `test/features/game/project_xp_test.dart` (amounts,
keys, merge/JSON, task / session / goal grants and undo, toggling nets 0,
deletions, the project achievements, sync reconciliation). The celebration
UI tests were removed with the game UI.

Quotes are tested against `FakeQuotesApi` (deterministic fallback, history
without future days, idempotent loves, injected failures, `pause` to observe
optimistic updates): `test/data/remote/quotes_api_test.dart` (HTTP requests
and parsing), `test/features/quotes/quotes_providers_test.dart` (local day,
offline cache, owner switch, optimistic love and rollback) and
`test/features/quotes/quotes_screens_test.dart` (Quotes screen, Saved
screen, Profile link, rollback snackbar, offline, no ads).

Sync is tested in `test/features/sync/` against `FakeHabitQuestApi` (which
behaves like the server: LWW, tombstones, `since`, offline / injected
failures) and `FakeConnectivityMonitor`: queue coalescing and persistence
across restarts, migration of pre-sync hive data, push then pull, LWW in both
directions, tombstones, offline → online, error isolation, cursors, the
double-XP scenarios, account switching, the controller's triggers / backoff,
and a widget test for the sync indicator.

## Release CI

[`.github/workflows/release.yml`](.github/workflows/release.yml) is the
production deployment flow: push a `release/vX.Y.Z` branch and it sets the
version, commits it back to the branch, and publishes the build to **Google
Play (open testing / `beta` track by default)** and **TestFlight**.

It uses plain GitHub Actions with the signing material in repository secrets
(no fastlane, no match repo): `r0adkll/upload-google-play` with a Play service
account for Android, and a distribution certificate + two App Store profiles +
`xcrun altool` with an App Store Connect API key for iOS. (The gratibum app,
used as a comparison, has no CI/CD at all: it is built and uploaded by hand,
with automatic Xcode signing and a keystore in a local `keys/` folder, so
there was nothing to reuse beyond the team ID `9QMS59N2BZ`.)

### Cutting a release

```sh
git switch main && git pull
git switch -c release/v1.0.2 && git push -u origin release/v1.0.2
```

`release/V1.0.2` and `release/1.0.2` work too. Anything else
(`release/v1.0`, `release/v1.0.2-rc1`, `release/v01.0.2`, …) fails the first
job with a clear error. `X.Y.Z` must be higher than the version live in the
App Store for a new App Store version, but TestFlight accepts any.

**Every push** to a release branch publishes a new build with a new build
number (the bot's own version commit doesn't trigger anything). To publish
again without a new commit, see *Getting a new build*.

### Getting a new build

E.g. a store rejected a build and you need a new one in the same release PR.
Each of these makes **one** new build with a new, higher build number, from
the current HEAD of the release branch:

| How | When |
|---|---|
| **Push a fix** to `release/vX.Y.Z` (directly, or merge a PR into it) | You changed code or config |
| **Add the label `build`** to the release PR (`release/vX.Y.Z` → `main`) | No code change; one click in the PR. The run removes the label when it ends (success or failure), so add it again for the next build |
| `gh workflow run release.yml --ref release/vX.Y.Z` (or *Actions → Release → Run workflow* → pick the branch) | No code change, from the terminal; also the fallback if the label does nothing |

Every run, whatever started it:

- sets `pubspec.yaml` to `X.Y.Z+N` (new `N`, see *Build numbers*) and pushes
  `chore(release): set version to X.Y.Z+N [skip ci]` to the release branch;
- renames the release PR to **Release X.Y.Z+N** (or opens it);
- uploads to Google Play (`PLAY_TRACK`, `PLAY_RELEASE_STATUS`) and TestFlight;
- creates or updates the draft GitHub Release `vX.Y.Z`;
- comments on the release PR: the build number, each job's result and the run
  link.

Notes:

- The label must exist once in the repo: `gh label create build --color
  0E8A16 --description "Start a release build (removed when the run ends)"`.
  Only labels on PRs **into `main`** whose head is a `release/**` branch of
  this repo build; other labels and PRs start a run whose jobs all skip.
- The label works because `pull_request` runs use the workflow file of the
  PR's merge ref, i.e. the release branch's `release.yml`. If the release PR
  has **merge conflicts** with `main`, GitHub has no merge ref and the label
  does nothing: resolve the conflicts or use `gh workflow run`.
- No `/build` comment command: `issue_comment` workflows (like the *Run
  workflow* button) always use the file on the **default branch** (`main`),
  so a comment trigger would only start working once this workflow is merged
  into `main`. The label needs nothing on `main`.
- No double builds: the bot's version commit is pushed with `GITHUB_TOKEN`
  (GitHub starts no workflow for those), carries `[skip ci]`, and the version
  job skips bot and version commits; the label run listens only to
  `labeled`, never to new commits, and removing the label starts nothing.
- Runs of the same branch (push, label, Run workflow) share one concurrency
  group: a new run waits for the running one, and an upload in progress is
  never cancelled. GitHub keeps at most one run *waiting*: if a third run
  arrives while one is running and one is waiting, the waiting one is
  cancelled (before it built anything) and the newest builds instead.

### Build numbers

`BUILD = github.run_number + BUILD_NUMBER_OFFSET` (repository variable,
default `100`), so `pubspec.yaml` becomes `X.Y.Z+BUILD`. Why this source:

- it goes up with every run of the workflow, on every release branch, even
  when two release branches start from the same `pubspec.yaml`;
- it needs no store API call (and so no extra permission or failure mode);
  querying Play and App Store Connect for their latest build number would
  need an extra Play edit plus an App Store Connect JWT on every run;
- the offset puts the first CI build (`run 1 → 101`) safely above the manual
  uploads so far (`1.0.1+2`), and lets you jump above anything uploaded by
  hand later: raise `BUILD_NUMBER_OFFSET`.

[`.github/scripts/bump_version.sh`](.github/scripts/bump_version.sh) refuses
to go down: if `pubspec.yaml` already has a build number `>= BUILD`, the run
fails and says how much to raise `BUILD_NUMBER_OFFSET` by. If `pubspec.yaml`
already says exactly `X.Y.Z+BUILD` (a *Re-run all jobs* of the same run), it
commits nothing and builds that commit again.

### What happens next

| Job | Runner | What it does |
|---|---|---|
| **Set version** | ubuntu-latest | Runs [`.github/scripts/bump_version.sh`](.github/scripts/bump_version.sh): reads `X.Y.Z` from the branch name and rewrites `version:` in `pubspec.yaml` to `X.Y.Z+BUILD` (see *Build numbers*). Commits `chore(release): set version to X.Y.Z+BUILD [skip ci]` as `github-actions[bot]` and pushes it to the **same release branch** with the default `GITHUB_TOKEN` (skipped when the version is already set). No loop: pushes made with `GITHUB_TOKEN` never start workflows, the message has `[skip ci]`, and the job skips bot and version commits. |
| **Open or update the release PR** | ubuntu-latest | `gh pr create` from the release branch into `main`, titled `Release X.Y.Z+BUILD`; if a PR for that branch is already open, renames it to the new `Release X.Y.Z+BUILD`. Only warns if GitHub doesn't allow Actions to create PRs (see *One-time setup*); the builds don't wait for it. |
| **Analyze and test** | ubuntu-latest | `flutter pub get`, `flutter analyze`, `flutter test` on the version commit. Both builds wait for this job and don't run if it fails. |
| **Android → Google Play** | ubuntu-latest | Java 21 (Android lint needs JDK 21+; the app still targets Java 17 bytecode), Flutter 3.47.5. Writes the upload keystore and `android/key.properties` from secrets, then runs `flutter build appbundle --release --dart-define=ENV=prod` with `ANDROID_REQUIRE_RELEASE_SIGNING=true` (no debug-key fallback in CI). Checks that the bundle is not debug-signed, keeps it as a run artifact, and uploads it with `r0adkll/upload-google-play` to the `PLAY_TRACK` track (default **`beta`** = open testing) of `ro.csm.perseveo`, with release status `PLAY_RELEASE_STATUS` (default `completed`). |
| **iOS → TestFlight** | `xcode-27` image (macOS 27), Xcode 27.2 (iOS 27.2 SDK; the job fails if the SDK is older than 27), Flutter 3.47.5 | Plugins come from Swift Package Manager (no CocoaPods; the resolved packages are cached). Imports the distribution `.p12` into a temporary keychain. Installs the two App Store profiles, after checking each one's bundle ID, that it's an App Store profile, and its entitlements (app: Sign in with Apple + App Group; widget: App Group). Switches the `Runner` and `HabitQuestWidgets` Release configurations to manual signing with [`ios/scripts/ci_manual_signing.sh`](ios/scripts/ci_manual_signing.sh) (on the CI checkout only, never committed), fills the profile names into [`ios/ExportOptions.plist`](ios/ExportOptions.plist), and runs `flutter build ipa --release --dart-define=ENV=prod`. Uploads the IPA to TestFlight with `xcrun altool` and the App Store Connect API key. The keychain, profiles and key are always deleted at the end. |
| **Draft GitHub Release** | ubuntu-latest | Only when both uploads succeeded: creates (or, for a later build of the same version, updates) a **draft** prerelease `vX.Y.Z` with `perseveo-X.Y.Z.aab` and `perseveo-X.Y.Z.ipa` attached. The repo is public; drafts and their files are visible only to people with write access. Publishing the draft (when the version goes live) creates the tag `vX.Y.Z` on the version commit. A version whose release is already published is left alone. |
| **Report on the release PR** | ubuntu-latest | Always runs last (also after a failure or cancel): comments on the release PR with the build number, each job's result and the run link, and, for a label run, removes the `build` label. |

The jobs run in this order: *Set version* → (*Open or update the release
PR*, *Analyze and test*) → (*Android*, *iOS* in parallel) → *Draft GitHub
Release* → *Report on the release PR*. Runs on the same branch are queued,
never cancelled mid-upload.

**Logs are public** (public repo). The workflow never prints secrets or the
files decoded from them; GitHub masks secret values, not values derived from
them, so keep it that way when editing the workflow.

Both platforms get the same version: `X.Y.Z` becomes Android `versionName` and
iOS `CFBundleShortVersionString` (the widget extension too). `BUILD` becomes
Android `versionCode` and iOS `CFBundleVersion`. The signed AAB and IPA are
also kept as run artifacts for 14 days.

Test the branch-name parsing and version bump locally (it works on temporary
copies of `pubspec.yaml`):

```sh
.github/scripts/test_bump_version.sh
```

### Release signing locally (Android)

`android/app/build.gradle.kts` signs **release** builds with the Play upload
key, read from `android/key.properties`:

```properties
storeFile=/absolute/path/to/upload-keystore.jks   # relative paths are relative to android/app/
storePassword=...
keyAlias=upload
keyPassword=...
```

It can also come from the `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` environment variables. With
neither, release builds fall back to the shared debug key, so a plain `flutter
build apk --release` still works (but can't be uploaded to Play). **Debug**
builds always use `android/app/debug.keystore`. `key.properties`, `*.jks`,
`*.keystore` (except `app/debug.keystore`), `*.p12`, `*.p8`,
`*.mobileprovision` and `client_secret_*.json` are gitignored.

### Secrets

Add them under *GitHub → Settings → Secrets and variables → Actions →
Repository secrets* of `firtacosmingmail/Perseveo`, or with `gh secret set
NAME` (it prompts for the value; `gh secret set NAME < file` reads a file).
Never commit any of these files.

| Secret | What it is | How to get it |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | The Play **upload** keystore (`.jks`), base64 | Generate it once: `keytool -genkeypair -v -keystore upload-keystore.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000` (keep the file and passwords in a password manager; losing it means asking Google for an upload key reset). Then `base64 -i upload-keystore.jks \| gh secret set ANDROID_KEYSTORE_BASE64` |
| `ANDROID_KEYSTORE_PASSWORD` | The keystore (store) password | The one you chose in `keytool`. `gh secret set ANDROID_KEYSTORE_PASSWORD` |
| `ANDROID_KEY_ALIAS` | Alias of the key in the keystore | `upload` in the command above. `keytool -list -keystore upload-keystore.jks` shows it |
| `ANDROID_KEY_PASSWORD` | The key password | Same as the store password unless you set a different one |
| `PLAY_SERVICE_ACCOUNT_JSON` | JSON key of a Google Cloud service account with release access in Play Console, as **plain JSON (not base64)** | 1. Google Cloud Console → IAM & Admin → Service accounts: create one (any project) and add a JSON key. 2. Enable the *Google Play Android Developer API* in that project. 3. Play Console → *Users and permissions* → invite the service account's email, with access to Perseveo and at least *Release to testing tracks* (plus *View app information*). 4. `gh secret set PLAY_SERVICE_ACCOUNT_JSON < service-account.json` |
| `IOS_DIST_CERT_P12_BASE64` | The **Apple Distribution** certificate plus private key of team `9QMS59N2BZ`, exported as `.p12`, base64 | Keychain Access → *My Certificates* → right-click "Apple Distribution: …" → Export → `.p12` with a password. (No certificate yet: Xcode → Settings → Accounts → Manage Certificates → + → Apple Distribution.) Then `base64 -i dist.p12 \| gh secret set IOS_DIST_CERT_P12_BASE64` |
| `IOS_DIST_CERT_PASSWORD` | The password you set when exporting the `.p12` | `gh secret set IOS_DIST_CERT_PASSWORD` |
| `IOS_PROVISIONING_PROFILE_BASE64` | **App Store** provisioning profile for the app, `ro.csm.perseveo`, with that certificate, base64 | developer.apple.com → Certificates, IDs & Profiles → Profiles → + → *App Store Connect* → App ID `ro.csm.perseveo` → the distribution certificate → name it (e.g. *Perseveo App Store*). The App ID must have **Sign in with Apple** and **App Groups** (`group.ro.csm.perseveo`) enabled *before* you create the profile. `base64 -i Habit_Quest_App_Store.mobileprovision \| gh secret set IOS_PROVISIONING_PROFILE_BASE64` |
| `IOS_WIDGETS_PROVISIONING_PROFILE_BASE64` | **App Store** provisioning profile for the WidgetKit extension, `ro.csm.perseveo.widgets`, base64 | Same steps with App ID `ro.csm.perseveo.widgets` (it needs **App Groups** with `group.ro.csm.perseveo`). `base64 -i Habit_Quest_Widgets_App_Store.mobileprovision \| gh secret set IOS_WIDGETS_PROVISIONING_PROFILE_BASE64` |
| `ASC_KEY_ID` | App Store Connect API key ID (10 characters) | App Store Connect → *Users and Access* → *Integrations* → *App Store Connect API* → *Team Keys* → generate a key with the **App Manager** (or Admin) role. Copy its Key ID |
| `ASC_ISSUER_ID` | The Issuer ID (a UUID) shown at the top of that page | Copy it from the page |
| `ASC_PRIVATE_KEY_P8_BASE64` | The downloaded `AuthKey_<KEYID>.p8`, base64. Apple lets you download it **only once** | `base64 -i AuthKey_ABC123DEFG.p8 \| gh secret set ASC_PRIVATE_KEY_P8_BASE64` |
| `REVENUECAT_IOS_KEY` | *Optional.* RevenueCat's **public** Apple API key (`appl_…`), passed to the iOS build as `--dart-define=REVENUECAT_IOS_KEY=…` ([docs/PLUS.md](docs/PLUS.md)) | RevenueCat → Project settings → API keys. `gh secret set REVENUECAT_IOS_KEY`. Not set: the build succeeds with no purchases (free plan, no project limit) |
| `REVENUECAT_ANDROID_KEY` | *Optional.* RevenueCat's **public** Google API key (`goog_…`), passed to the Android build as `--dart-define=REVENUECAT_ANDROID_KEY=…` | Same page. `gh secret set REVENUECAT_ANDROID_KEY`. Not set: no purchases |
| `POSTHOG_API_KEY` | *Optional.* The PostHog project API key (`phc_…`, EU project), passed to both release builds as `--dart-define=POSTHOG_API_KEY=…` ([Product analytics](#product-analytics-posthog)) | PostHog → Project settings → Project API key. `gh secret set POSTHOG_API_KEY`. If it is not set the builds still succeed, with analytics off (no-op) |

The workflow reads each profile's name and UUID itself, and fails with a
clear error if a secret is missing, a profile is for the wrong bundle ID, is
not an App Store profile, or lacks an entitlement. Profiles expire after a
year and become invalid when their certificate is revoked; then regenerate
them and update the secrets. If you add a capability to either target later,
regenerate that profile too.

**Status on 2026-12-12** (`gh secret list`, names only): set:
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
`ANDROID_KEY_PASSWORD`. **Missing**: `PLAY_SERVICE_ACCOUNT_JSON`,
`IOS_DIST_CERT_P12_BASE64`, `IOS_DIST_CERT_PASSWORD`,
`IOS_PROVISIONING_PROFILE_BASE64`, `IOS_WIDGETS_PROVISIONING_PROFILE_BASE64`,
`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY_P8_BASE64`. Until they exist the
Android job builds the signed AAB (kept as an artifact) and then fails at the
Play upload, and the iOS job fails at the certificate step, each with
`secret … is not set`.

Optional repository **variables** (*Variables* tab, not secrets; `gh variable
set NAME --body VALUE`). None is set today, so the defaults apply:

| Variable | Default | Use |
|---|---|---|
| `PLAY_TRACK` | `beta` | Play track to upload to: `beta` (open testing), `alpha` (closed testing), `internal`, or `production`. New *personal* Play accounts get open testing and production only after the 14-day / 12-tester closed test; until then set `alpha`. `production` also needs the *Release to production* permission for the service account. |
| `PLAY_RELEASE_STATUS` | `completed` | Set it to `draft` while the app is still a draft in Play Console (Play rejects `completed` releases for draft apps), or to review every release in Play Console before rolling it out. `completed` rolls out to the track's testers at once. |
| ~~`FF_PAYWALL`~~ | (removed) | No longer read by the workflow: the paywall is a remote flag (*Feature flags* > *Remote flags*). Leave it unset; it can be deleted (`gh variable delete FF_PAYWALL`). |
| `BUILD_NUMBER_OFFSET` | `100` | Added to the run number to get the build number (see *Build numbers*). Raise it if a build was uploaded by hand with a higher number, or if the run fails with "Build numbers must only go up". Never lower it. |

### One-time setup before the first release

**GitHub**

1. *Settings → Actions → General → Workflow permissions*:
   - *Read repository contents and packages permissions* (the default, set
     today) is enough: the workflow asks for `contents: write` only in the
     *Set version* and *Draft GitHub Release* jobs, which pushes the version
     commit with the default `GITHUB_TOKEN`, and for `pull-requests: write` /
     `issues: write` only in the two PR jobs (rename, comment, remove the
     `build` label). (*Read and write permissions* works too.)
   - Tick **Allow GitHub Actions to create and approve pull requests** for the
     *Open PR into main* job. It is **off** today
     (`gh api repos/firtacosmingmail/Perseveo/actions/permissions/workflow`
     → `"can_approve_pull_request_reviews": false`); without it that job only
     warns and you open the release PR by hand.
2. Branch protection or rulesets must let `github-actions[bot]` push to
   `release/*` branches (the version commit). None exist today.
3. Add all the secrets above, and the variables you need.

**Google Play**

1. Create the app in Play Console with package name `ro.csm.perseveo`,
   and finish the required *App content* forms (privacy policy, ads: yes, data
   safety, content rating, target audience).
2. Keep **Play App Signing** enabled (the default for new apps), with the
   upload key from `ANDROID_KEYSTORE_BASE64` as the **upload key**. Google
   then holds the app signing key.
3. **The first upload must be manual**: the Play API can't upload to an app
   that has never had a build. Build a signed bundle locally (with
   `android/key.properties` pointing at the upload keystore) using `flutter
   build appbundle --release`, or download the `android-aab-…` artifact from
   a release run. Upload it in Play Console → *Testing → Closed testing →
   Alpha* (create the release there). Set `PLAY_RELEASE_STATUS=draft` until
   the app has passed review.
4. Set up the testers of the track CI uploads to: for `beta` (open testing,
   the default) choose the countries and publish the open-testing track once
   in Play Console; for `alpha` add an email list or Google Group. If open
   testing is still locked for the account, set `PLAY_TRACK=alpha`.
5. Add the service account to Play Console (see `PLAY_SERVICE_ACCOUNT_JSON`):
   app permission **Release to testing tracks** (enough for `beta`/`alpha`/
   `internal`) and **View app information**.
6. **Google sign-in**: in Google Cloud → *Credentials*, add Android OAuth
   clients (package `ro.csm.perseveo`) for the **SHA-1 of the upload key**
   (`keytool -list -v -keystore upload-keystore.jks -alias upload`) **and the
   SHA-1 of the Play app signing key** (Play Console → *Test and release →
   App integrity → App signing*). Builds installed from Play are signed with
   the app signing key, so without that client Google sign-in fails in
   store builds. See [Sign in with Google & Apple](#sign-in-with-google--apple).

**Apple**

1. In developer.apple.com, make sure the App IDs `ro.csm.perseveo` (Sign
   in with Apple + App Groups) and `ro.csm.perseveo.widgets` (App Groups),
   and the App Group `group.ro.csm.perseveo`, exist. Xcode's automatic
   signing usually created them already.
2. Create an Apple Distribution certificate if the team has none, and the two
   App Store profiles (see the secrets table).
3. Create the app in App Store Connect (*Apps → + → New App*, bundle ID
   `ro.csm.perseveo`, SKU of your choice). TestFlight uploads fail until
   the app record exists.
4. Create the App Store Connect API key (see `ASC_*` above).
5. In TestFlight, add internal testers. Each build also needs the export
   compliance answer: answer it in App Store Connect per build, or add
   `ITSAppUsesNonExemptEncryption` to `ios/Runner/Info.plist` once you have
   decided the correct value for the app.

### When something fails

- **Set version fails on the branch name**: delete the branch and push one
  named `release/vX.Y.Z`.
- **Set version: "Build numbers must only go up"**: `pubspec.yaml` already
  has a higher build number than `run number + BUILD_NUMBER_OFFSET`. Raise
  `BUILD_NUMBER_OFFSET` by the amount in the message and run the workflow
  again.
- **Set version: push rejected**: someone pushed to the branch during the
  run; that push started its own run, so nothing to do.
- **Analyze/test fails**: fix it on the release branch and push; the push
  starts a new run with a new build number.
- **One store upload failed** (e.g. a missing secret): fix the cause, then
  *Re-run failed jobs* (same commit and build number), or start a new build
  (label `build` or `gh workflow run`, new build number; see *Getting a new
  build*). If the other store already got
  that build, *Re-run failed jobs* is the right choice; the draft GitHub
  Release is created once both uploads succeeded.
- **Play: "APK specifies a version code that has already been used"**: raise
  `BUILD_NUMBER_OFFSET` (a build was uploaded outside CI) and run the
  workflow manually.
- **Play: "Only releases with status draft may be created on draft app"**:
  set `PLAY_RELEASE_STATUS=draft`.
- **Label `build` added, but no build**: the Release run shows every job
  skipped if the PR is not `release/**` → `main`; no run at all means the PR
  has merge conflicts with `main` (no merge ref). Use `gh workflow run
  release.yml --ref release/vX.Y.Z`. If the label is still on the PR after a
  run (the *Report* job could not remove it), remove it by hand before adding
  it again.

## Backend (Supabase)

The backend lives in [`supabase/`](supabase/) and targets the Supabase project
`fwikodmrfoorbstmkedx`. The app talks only to Edge Functions; the HTTP contract
(endpoints, JSON shapes, error codes, last-write-wins and delta-pull cursors) is
in **[supabase/API.md](supabase/API.md)**.

```
supabase/
  config.toml                 # local stack + per-function settings (verify_jwt)
  migrations/                 # schema, RLS policies, LWW SQL functions
  functions/
    _shared/                  # cors, errors, auth, validation, mapping, LWW, stores
    auth-register|auth-login|auth-refresh|auth-logout/
    habits/ check-ins/ game-state/
    projects/ goals/ time-blocks/ plan-tasks/ consistent-actions/ session-marks/
    profile/ auth-change-password/ account-delete/
    tests/                    # Deno unit tests + e2e_smoke.ts
  .env.example                # placeholders only, never commit real keys
```

Tables `profiles` (created by a trigger on sign-up), `habits`, `check_ins`,
`game_state` and the Projects tables (`projects`, `goals`, `plan_tasks`,
`time_blocks`, `consistent_actions`, `session_marks`) each belong to `auth.uid()` and have row-level security with
select/insert/update/delete policies. The functions create their Supabase
client with the anon key plus the caller's JWT, so RLS applies to every query;
the service-role key is used only by `account-delete` (for
`auth.admin.deleteUser`, see [Profile & account](#profile--account)).

### 1. Install the Supabase CLI

```sh
brew install supabase/tap/supabase      # macOS (or: npm i -D supabase, scoop, …)
supabase --version
brew install deno                       # only for running the Deno tests/checks
```

Docker is needed only for the local stack.

### 2. Link the project and push the migrations

```sh
supabase login
supabase link --project-ref fwikodmrfoorbstmkedx   # asks for the database password
supabase db push                                    # applies supabase/migrations/*
```

### 3. Deploy the Edge Functions

`verify_jwt` is **off for every function** (set in `supabase/config.toml`):

| Function | verify_jwt | Why |
|---|---|---|
| `auth-register`, `auth-login`, `auth-refresh`, `auth-oauth` | off | called without a user token |
| `auth-logout`, `habits`, `check-ins`, `game-state`, `projects`, `goals`, `time-blocks`, `plan-tasks`, `consistent-actions`, `session-marks`, `plan-prompts`, `profile`, `auth-change-password`, `account-delete` | off | the function validates the bearer token itself (`supabase.auth.getUser`) so a bad token gets the contract's `401 {"error":{"code":"unauthorized"}}` body instead of the gateway's own format; data is still only reachable with the user's JWT through RLS |
| `feature-flags` | off | works signed in (tester check) and signed out (no `Authorization` header), like `quotes`; a present but invalid token gets the contract's `401`. Reads its two tables with the service role, server side only |

```sh
supabase functions deploy auth-register --no-verify-jwt
supabase functions deploy auth-login    --no-verify-jwt
supabase functions deploy auth-refresh  --no-verify-jwt
supabase functions deploy auth-logout   --no-verify-jwt
supabase functions deploy auth-oauth    --no-verify-jwt
supabase functions deploy habits        --no-verify-jwt
supabase functions deploy check-ins     --no-verify-jwt
supabase functions deploy game-state    --no-verify-jwt
supabase functions deploy profile auth-change-password account-delete --no-verify-jwt
supabase functions deploy projects goals time-blocks plan-tasks consistent-actions session-marks plan-prompts --no-verify-jwt
supabase functions deploy feature-flags --no-verify-jwt
# or all at once (uses config.toml): supabase functions deploy
```

**Deploy status (remote feature flags, #84): deployed: yes, live since
2026-12-30** on `fwikodmrfoorbstmkedx`, with Cosmin's approval, before the
1.0.5 release (older apps never call it). Applied:

- Migration `20261230120000_feature_flags.sql` (additive: the
  `feature_flags` and `feature_flag_testers` tables, RLS on with no
  policies, service role only, four seed rows all disabled).
- Functions: the new `feature-flags` (v1), and `account-delete` (v9; its
  `USER_TABLES` now also empties `feature_flag_testers`).

Commands used:

```bash
supabase db push --project-ref fwikodmrfoorbstmkedx --dry-run --skip-vault   # listed ONLY 20261230120000_feature_flags
supabase db push --project-ref fwikodmrfoorbstmkedx --skip-vault
supabase migration list --project-ref fwikodmrfoorbstmkedx                   # all 17 local migrations are on the remote
supabase functions deploy feature-flags account-delete --project-ref fwikodmrfoorbstmkedx --no-verify-jwt
supabase functions list --project-ref fwikodmrfoorbstmkedx
```

Checked after the deploy: both functions are ACTIVE with `verify_jwt` false.
`GET feature-flags?platform=ios&build=1` with only the anon `apikey` answers
`200` `{"flags":{"paywall":false,"rewardedAds":false}}` (booleans only); with
`Authorization: Bearer invalid` `401`; a `POST` `405`; `habits` and
`check-ins` answer `401` without a token. No testers were added and no flag
was enabled (that is the runbook's step, for Cosmin).

**Deploy status (bad-day kit sync: plan prompts, and project colours):
deployed: yes, live since 2026-12-25** on `fwikodmrfoorbstmkedx`, deployed
together before the app release that uses them. Applied:

- Migration `20261216120000_plan_prompts.sql` (additive: the `plan_prompts`
  table, RLS, the LWW functions `upsert_plan_prompt(s)`,
  `soft_delete_plan_prompt`, `pull_plan_prompts`).
- Migration `20261221120000_project_color.sql` (additive: the nullable
  `projects.color` column with the `projects_color_check` constraint, and
  `upsert_project` replaced with the same signature, so a write that omits
  `color`, from an older app, keeps the stored colour).
- Functions: the new `plan-prompts` (v1), `projects` (v5, reads and writes
  the colour) and `account-delete` (v8). The live `account-delete` was
  downloaded and diffed first: its `_shared/supabase_account.ts` did not
  yet empty `plan_prompts`, so it was redeployed.

Commands used:

```bash
supabase db push --project-ref fwikodmrfoorbstmkedx --dry-run --skip-vault   # listed ONLY 20261216120000_plan_prompts and 20261221120000_project_color
supabase db push --project-ref fwikodmrfoorbstmkedx --skip-vault
supabase migration list --project-ref fwikodmrfoorbstmkedx                   # all 16 local migrations are on the remote
supabase functions deploy plan-prompts projects account-delete --project-ref fwikodmrfoorbstmkedx --no-verify-jwt
supabase functions list --project-ref fwikodmrfoorbstmkedx
```

Checked after the deploy: the three functions are ACTIVE with `verify_jwt`
false. With no token, `plan-prompts`, `projects`, `habits`, `check-ins` and
`POST account-delete` all answer `401`.

**Deploy status (functions resync with `main` after PRs #31, #36, #37,
#38): deployed: yes, live since 2026-12-05** on `fwikodmrfoorbstmkedx`.
Functions only: the dry run listed no pending migration (the last one,
`20261204120000_focus_session_plan`, was already live). The live code of
every function was downloaded (`supabase functions download`) and diffed
against `main`, including the `_shared` files each one imports. 24 of 25
differed, almost all only through `_shared` (`supabase.ts`, `mapping.ts`,
`validation.ts`, `errors.ts`, `resource.ts`, `projects_*`, `auth.ts`,
`supabase_auth.ts`, `account.ts`, `quotes.ts`). The oldest bundles (auth
functions, `habits`, `check-ins`, `game-state`, `profile`, `quotes`) predated
several shared-code changes. One visible change: `auth-register` now passes
`emailRedirectTo` (the `CONFIRM_SUCCESS_URL` secret, or the hosted
confirmation page) to sign-up. `focus-sessions` matched live and was not
redeployed. No live-only functions. Commands used:

```sh
supabase db push --project-ref fwikodmrfoorbstmkedx --dry-run --skip-vault   # "Remote database is up to date"
supabase functions deploy account-delete admin-quotes admin-stats auth-change-password auth-confirm auth-login auth-logout auth-oauth auth-refresh auth-register check-ins consistent-actions game-state goal-profiles goals habits plan-tasks profile projects quote-loves quotes session-marks session-overrides time-blocks --project-ref fwikodmrfoorbstmkedx --no-verify-jwt
supabase functions list --project-ref fwikodmrfoorbstmkedx
```

Checked after the deploy: all 25 functions are ACTIVE with `verify_jwt`
false. With no token, every data or user function answers 401 (`habits`,
`check-ins`, `game-state`, `projects`, `goals`, `time-blocks`, `plan-tasks`,
`consistent-actions`, `session-marks`, `session-overrides`, `goal-profiles`,
`focus-sessions`, `profile`, `admin-stats`, `admin-quotes`, `quote-loves`,
`POST quotes`, `account-delete`, `auth-change-password`, `auth-logout`). The
public ones behave as designed: `GET quotes` 200 (anonymous read), and
`auth-login`, `auth-register`, `auth-refresh` and `auth-oauth` 400 on an
empty body. `auth-confirm` without `token_hash` returns 303 to
`error.html?reason=missing`.

**Deploy status (focus plan sync: the work / break plan on
`focus_sessions`): deployed: yes, live since 2026-12-03** on
`fwikodmrfoorbstmkedx`. Migration
`20261204120000_focus_session_plan.sql` adds three nullable columns
(`work_minutes`, `break_minutes`, `skipped_breaks integer[]`) with named
checks `focus_sessions_plan_*` and replaces `upsert_focus_session` (same
signature) so a write without the plan keys keeps the stored plan; the
`focus-sessions` function accepts and returns the fields (contract:
`supabase/API.md` "FocusSession"). Additive: old app builds keep syncing
(they omit the keys; `null` plan = plain timer). The new app also works
against the old backend (it keeps its local plan when a pull lacks one),
and the plan now reaches other devices. Commands used:

```sh
supabase db push --project-ref fwikodmrfoorbstmkedx --dry-run --skip-vault   # must list ONLY 20261204120000_focus_session_plan.sql
supabase db push --project-ref fwikodmrfoorbstmkedx --skip-vault
supabase migration list --project-ref fwikodmrfoorbstmkedx
supabase functions deploy focus-sessions --project-ref fwikodmrfoorbstmkedx --no-verify-jwt
supabase functions list --project-ref fwikodmrfoorbstmkedx
```

Checked after the deploy: the dry run listed only
`20261204120000_focus_session_plan.sql`; `migration list` shows local and
remote matching (14 migrations); `focus-sessions` is ACTIVE (version 2,
`verify_jwt` false); `focus-sessions`, `habits` and `check-ins` answer 401
without a token.

**Deploy status (Release A: focus timer, missed block, goal habits,
onboarding): deployed: yes, live since 2026-12-01** on
`fwikodmrfoorbstmkedx`. Migrations `20261130120000_habit_goal_link`
(`habits.goal_id`), `20261201120000_focus_sessions`,
`20261202093000_session_overrides` and `20261203120000_goal_profiles`
(additive only: new tables and one nullable column), then the functions
`focus-sessions`, `session-overrides`, `goal-profiles` (new), `habits`
(accepts `goalId`) and `account-delete` (empties the new tables). Old app
builds keep syncing (they never send `goalId`), and `consistent-actions`
stays. Commands used:

```sh
supabase db push --project-ref fwikodmrfoorbstmkedx --dry-run --skip-vault   # must list only the pending Release A migrations
supabase db push --project-ref fwikodmrfoorbstmkedx --skip-vault
supabase migration list --project-ref fwikodmrfoorbstmkedx
supabase functions deploy focus-sessions session-overrides goal-profiles habits account-delete --project-ref fwikodmrfoorbstmkedx --no-verify-jwt
```

Checked after the deploy: `focus-sessions`, `session-overrides`,
`goal-profiles`, `habits`, `check-ins` and `account-delete` answer 401
without a token. Note: the first push stopped at `focus_sessions` because
its named constraint clashed with the auto-named column check
(`focus_sessions_outcome_check`); it was renamed to
`focus_sessions_outcome_ended_check` and the rest pushed cleanly.

**Deploy status (Projects rework: goals, project time blocks, text
consistent actions): live since 2026-11-27.** Migration
`20261127120000_goals_time_blocks.sql` renames `targets` → `goals`, turns
`consistent_actions` into project `time_blocks` (back-filled), re-points
`session_marks` and creates the new `consistent_actions` table. Deploy the
database and the functions back to back (between the two steps the old
functions fail), then delete the old `targets` function:

```sh
supabase migration list                 # only 20261127120000 must be pending
supabase db push --dry-run              # must list only 20261127120000_goals_time_blocks.sql
supabase db push
supabase functions deploy projects goals time-blocks plan-tasks consistent-actions session-marks admin-stats account-delete --no-verify-jwt
supabase functions delete targets
```

Risks: app builds from before the rework call `/targets` (gone) and the old
shapes of `/consistent-actions`, `/plan-tasks` and `/session-marks`, so their
Projects sync fails (habits keep syncing) until they update. The new app
resets its Projects pull cursors on first launch (one full pull).

On 2026-11-27 these exact commands ran on `fwikodmrfoorbstmkedx` (the
migration list and the dry run showed only `20261127120000` pending). Before
the push a data-only backup of `public` was taken with
`supabase db dump --linked --data-only -s public -f <scratch dir outside the repo>/pre-rework-data.sql`
(never committed). Verified right after: `goals`, `time-blocks`,
`consistent-actions`, `projects`, `plan-tasks` and `session-marks` answer 401
without a token; `habits` and `check-ins` still answer 401 without a token;
`/targets` returns 404; `supabase migration list` shows `20261127120000`
applied; a read-only count found 2 goals, 4 time blocks (all with
`project_id`), 8 session marks, 2 projects and 7 plan tasks, the same rows
as before the rename. The backup was checked before the push (non-empty;
2 `targets`, 4 `consistent_actions` and 8 `session_marks` rows). Further
token-less checks: the 401 body is the usual `unauthorized` error, an
invalid bearer also gets 401, CORS preflight answers 200; RLS is on with the
four `*_own` policies on `goals`, `time_blocks`, `consistent_actions`,
`plan_tasks` and `session_marks`; the `upsert_*`, `pull_*` and
`soft_delete_*` SQL functions exist for goals, time blocks and consistent
actions, and no `*target*` function is left. A signed-in push/pull
round-trip on `/goals` and `/time-blocks` (the debug app on a phone) was not
run that day (no device connected).

Rollback notes (Projects rework). There is no down migration. If the rework
must be undone: (1) redeploy the previous functions from the commit before
the rework (`git worktree add` that commit, then
`supabase functions deploy projects targets plan-tasks consistent-actions session-marks admin-stats account-delete --no-verify-jwt`
from it) and `supabase functions delete goals time-blocks`; (2) write a new
forward migration that drops the new `consistent_actions` table, renames
`time_blocks` → `consistent_actions` and `goals` → `targets` (with their
constraints, indexes, triggers and policies), restores
`plan_tasks.target_id` and the `target_id` link of the actions, and
re-points `session_marks`; (3) if data was lost, restore the rows from the
pre-rework data backup. Never edit `20261127120000` in place, and never
`supabase config push`. App builds from after the rework would then stop
syncing Projects until they are rolled back too.

**Deploy status (Projects, first version): live since 2026-11-18.** On
`fwikodmrfoorbstmkedx`: migrations `20261114120000_projects.sql` and
`20261114130000_admin_stats_projects.sql` applied with `supabase db push`
(only those two were pending), then
`supabase functions deploy projects targets plan-tasks consistent-actions
session-marks habits check-ins account-delete admin-stats --no-verify-jwt`
(`habits`, `check-ins` and `account-delete` share the changed `_shared/`
code; `admin-stats` for the v2 stats). Live smoke test that day, with a
throwaway user created and deleted through the Auth admin API: the five
Projects functions answer 401 without a token; push + pull (and delta
pull) of one project, target, plan task, consistent action and session mark,
LWW refusing an older write; habits and check-ins push/pull still work;
`GET /quotes` anonymous → 200; `admin-stats` → 403 for the non-admin; the
live `admin_stats` SQL returns the new Projects fields; deleting the user
removed all its rows (cascade). Note: a service-role bearer gets 401 from
`admin-stats`/`admin-quotes` on live (the runtime's
`SUPABASE_SERVICE_ROLE_KEY` is not the legacy key the CLI lists); admins
sign in with an email from `QUOTE_ADMINS` instead.

### 4. Secrets and auth settings

The functions need **no custom secrets**: `SUPABASE_URL` and
`SUPABASE_ANON_KEY` (and `SUPABASE_SERVICE_ROLE_KEY`, used server-side by
`account-delete` only) are injected by the Edge Runtime. If you add one later, use
`supabase secrets set NAME=value` (or `supabase secrets set --env-file
supabase/.env`) and list it in `supabase/.env.example` with a placeholder.
Never commit keys.

In the dashboard (Authentication → Sign In / Providers → Email), decide
whether "Confirm email" is on. When it is, `auth-register` answers
`{"session":null,"needsConfirmation":true}` and the user must confirm before
logging in.

The app has the URL and the anon (public) key built in
(`lib/core/config/env.dart`), overridable with `--dart-define`
(see [Environment config](#environment-config)).

### 5. Run locally

```sh
supabase start                 # Postgres, Auth, API gateway in Docker; applies migrations
supabase db reset              # re-apply migrations from scratch
supabase functions serve       # serves all functions at http://127.0.0.1:54321/functions/v1/
supabase status                # shows the local anon key
```

Local email confirmation is off (`[auth.email] enable_confirmations = false`).

### 6. Checks and tests

```sh
cd supabase/functions
deno task check                # type-check all functions and tests
deno task lint
deno task test                 # unit tests: validation, mapping, LWW, routing, auth errors
# end-to-end against the local stack (or a deployed project):
SUPABASE_URL=http://127.0.0.1:54321 SUPABASE_ANON_KEY=<anon key> \
  deno run --allow-net --allow-env tests/e2e_smoke.ts
```
