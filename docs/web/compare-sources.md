# Comparison page sources

Page: `/compare/perseveo-vs-ticktick-vs-timealign` (data in `web-app/lib/content/compare.ts`).

The copy is Cosmin's (27 December 2026). Every competitor figure in it was re-checked read-only on the public pages below on **27 December 2026**. The page no longer shows a "Last checked" line (Cosmin, PR #83); the date is kept here as an internal note. US prices. The earlier baseline was `founder/competitors.md` / `founder/competitors.csv` (12 December 2026).

## Result of the 27 December 2026 check

Every figure in Cosmin's copy matched its source, so no figure was changed. Things worth knowing:

- **TimeAlign Apple Health:** the sources disagree. The App Store listing (S3) puts "Apple Health sync" under Pro; the pricing page (S4) lists "Apple Health workouts" and "Weekly reports and insights" under Free. Cosmin's copy says nothing about Apple Health or weekly reports, and the page keeps it that way.
- **TimeAlign iPad:** S3's compatibility lists iPhone and Apple Watch only; S4 never mentions iPad. The page says "iPhone" only.
- **TimeAlign monthly price:** S3 has both "TimeAlign Pro (Monthly) $7.99" and a non-Pro "TimeAlign Monthly Subscription $7.99" (plus "TimeAlign Annual Subscription $47.99", Pro Student $34.99/yr and $4.99/mo, Early Bird $34.99). The page shows Pro: $59.99 a year or $7.99 a month, which S3 names explicitly. S4 shows Pro as "$60/year" ("$5/month, billed annually").
- **TickTick calendar view:** S2's comparison row "Calendar View" did not render as text on this check; the 12 Dec research recorded it as "Basic / Unlimited", and S1 lists "Full access to calendar views" under Premium. "Basic unless you pay" rests on those two.

## Sources

- **S1. TickTick on the US App Store**: https://apps.apple.com/us/app/ticktick-to-do-list-calendar/id626144601 (checked 27 Dec 2026)
- **S2. TickTick Premium page**: https://ticktick.com/about/upgrade (checked 27 Dec 2026)
- **S3. TimeAlign on the US App Store**: https://apps.apple.com/us/app/timealign-plan-track-align/id6448807385 (checked 27 Dec 2026; app name "TimeAlign: Plan Track Align")
- **S4. TimeAlign pricing page**: https://www.timealignapp.com/pricing (and the home page https://www.timealignapp.com/), checked 27 Dec 2026
- **S5. founder/competitors.md / founder/competitors.csv** (12 Dec 2026)
- **P1. README.md** on main: what Perseveo builds today
- **P2. founder/features.md**: paid plans and AI are not built
- **P3. App code in `lib/`** (Flutter), cited by file below
- **P4. Issue #61** (`gh issue view 61`), "Perseveo Plus subscription": Cosmin's pricing decision (Dec 2026). On 27 Dec 2026 he decided the website presents both plans as live now (Free vs Plus, with prices), with several projects and the widgets as Plus features

## Claim → source → date checked

### TickTick

| Claim on the page | Source | Checked |
|---|---|---|
| Built around tasks and lists | S5 ("feature match, not goal-centred"); S1 | 27 Dec 2026 |
| Calendar view, basic unless you pay | S2 ("Calendar View" row; "Multiple Calendar Views" on Premium), S1 ("Full access to calendar views" on Premium), S5 ("Basic / Unlimited") | 27 Dec 2026 |
| Up to 2 reminders on each task for free | S2 table "Task Reminders 2 / 5"; S1 Premium "Add up to 5 reminders to each task" | 27 Dec 2026 |
| Pomo timer | S1 ("Use the Pomo Timer to stay focused") | 27 Dec 2026 |
| When you miss a session: not listed* | Not found on S1 or S2 | 27 Dec 2026 |
| Habit tracking; free plan covers 5 habits | S2 ("Habit Count 5 / 299"); S1 ("Set goals to build habits") | 27 Dec 2026 |
| Free plan covers 9 lists | S2 ("9 Lists, 99 Tasks per list"; "List Count 9 / 299") | 27 Dec 2026 |
| iPhone, iPad, Apple Watch, Android, web, desktop | S1 (iPhone, iPad, Apple Watch); S2 banner "All Platforms"; S5 ("iOS, Android, web, desktop"). Mac/Windows are not named by any source, so the page says "desktop" | 27 Dec 2026 |
| $49.99 a year or $4.99 a month | S1 in-app purchases ("Annual TickTick Premium $49.99", "Monthly TickTick Premium $4.99"); S2 ("US$49.99/Year") | 27 Dec 2026 |
| Rated 4.9 on the US App Store, about 48,000 ratings | S1 ("4.9 out of 5", "48K Ratings") | 27 Dec 2026 |

### TimeAlign

| Claim on the page | Source | Checked |
|---|---|---|
| Weekly goals across areas of your life | S3 ("Connect goals and Life Areas to calendar time"); S4 | 27 Dec 2026 |
| Blocks you schedule per goal | S3 (goals connected to calendar time, one timeline) | 27 Dec 2026 |
| Block reminders not listed* | Not found on S3 or S4 (only weekly-report notifications are mentioned) | 27 Dec 2026 |
| In-app tracking timer | S3 ("Start a timer in the app. Use widgets and Live Activities"); no focus/Pomodoro timer described | 27 Dec 2026 |
| Pro's AI coach proposes changes | S3 ("AI THAT PROPOSES. YOU DECIDE. (PRO) … It can suggest next steps and schedule adjustments"); S4 ("AI Coach" under Pro) | 27 Dec 2026 |
| Alignment Score, daily and weekly | S4 Free list ("Daily and weekly Alignment Score"); S3 ("Alignment Score and weekly feedback", release notes on the daily ring and weekly ring) | 27 Dec 2026 |
| iPhone; Android in beta sign-up | S3 compatibility (iPhone, Apple Watch; no iPad); S4 ("Join the Google Play beta" badge, "Join the Android waitlist", FAQ "Coming soon. Join the waitlist to get early access.") | 27 Dec 2026 |
| Pro: $59.99 a year or $7.99 a month | S3 ("TimeAlign Pro (Annual) $59.99", "TimeAlign Pro (Monthly) $7.99"); S4 ("$60/year") | 27 Dec 2026 |
| Free plan: three active goals and a single calendar | S3 ("one calendar, and up to three active goals"); S4 ("3 active goals") | 27 Dec 2026 |
| Apple Watch tracking on Pro | S3 ("With Pro, track from Apple Watch"); S4 ("Apple Watch is a Pro feature") | 27 Dec 2026 |
| A record of where your hours went | S3 ("Compare planned time with lived time"); S4 ("Unlimited time tracking") | 27 Dec 2026 |

### Perseveo (what main builds today)

| Claim on the page | Source | Checked |
|---|---|---|
| Setup asks what you want to finish, by when and when you're free; ends with the first week booked | P1 "Guided setup" (seven steps, ends with weekly time blocks) | 27 Dec 2026 |
| Clash warnings during setup; several projects, each with its own date and blocks, checked for clashes | docs/PROJECTS.md (setup: "Overlaps only warn here"); P1 "No overlapping time blocks" (across all projects); P3 `lib/features/projects/domain/overlap.dart` | 27 Dec 2026 |
| Reminder 15 minutes before and at the start, with Start focus opening the timer | P1 intro and "Projects notifications" | 27 Dec 2026 |
| Focus timer built into every block | P1 "Focus timer" | 27 Dec 2026 |
| "37 days left. 9 of 24 sessions done." (days-left countdown and sessions done of needed) | P3 `lib/features/projects/domain/goal_progress.dart` (`daysLeftUntil`, "37 days left", "9 of 24 sessions done"), `goal_progress_card.dart`; P1 "Toward the date" | 27 Dec 2026 |
| A missed day resets none of it; no streak to lose | P1 (missed-block sheet: no "missed", "failed" or streak wording; the progress views never reset) | 27 Dec 2026 |
| Works offline | P1 intro ("offline-first … works without a connection") and "Offline-first sync" | 27 Dec 2026 |
| Missed session: move it to a free slot this week, do 10 minutes now, or let it go | P1 "Plans change"; P3 `lib/features/projects/ui/missed_block_sheet.dart` | 27 Dec 2026 |
| Two sessions in a row slip → offers a lighter plan | P1 "Bad-day kit"; P3 `bad_day_sheets.dart`, `analytics_events.dart` | 27 Dec 2026 |
| iPhone, iPad, Android (no web app: Cosmin, PR #83, 27 Dec 2026) | P1 intro; `ios/Runner.xcodeproj` `TARGETED_DEVICE_FAMILY = "1,2"` (iPhone and iPad) | 27 Dec 2026 |
| Free plan: one project with the full feature set, small banner ads that never appear on the focus timer | P4 ("Free: one project (active goal) and the full loop, with banner ads (never on the timer)"); P1 "Advertising (AdMob)" | 27 Dec 2026 |
| Perseveo Plus: unlimited projects, no ads, all home-screen widgets including the Pomodoro widget | P4 ("Perseveo Plus") | 27 Dec 2026 |
| Plus: $2.99 / €2.99 a month or $29.99 / €29.99 a year, both with a 2-week free trial; other countries priced in local currency by the stores | P4 ("Plus is a subscription"; "Other countries' prices are set in App Store Connect and Play Console"; "Both plans come with a 2-week free trial. There is no founding/launch price.") | 27 Dec 2026 |
| Several projects ("Can I plan more than one goal?") need Plus; the free plan covers one | P4 (`maxActiveProjects: 1` on Free) | 27 Dec 2026 |
| No AI; the plan comes from your setup answers | P1 ("paid plans and AI are not built yet"); P2 | 27 Dec 2026 |

**Perseveo pricing → issue #61 (Cosmin's decision).** The only Perseveo prices on the site are the Plus prices above (US dollars and euros). No AI claim, no "Pro", no launch or founding price, and never "free forever". Pro (AI) is parked and is not mentioned.
