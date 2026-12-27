# Comparison page sources

Page: `/compare/perseveo-vs-ticktick-vs-timealign` (data in `web-app/lib/content/compare.ts`).

The baseline is `founder/competitors.md` and `founder/competitors.csv` (researched 12 December 2026; the CSV rows for TickTick and TimeAlign are dated 2026-12-09 and 2026-11-20). Every competitor figure was re-checked read-only on the public pages below on **27 December 2026**, the "Last checked" date shown on the page. US prices.

## What changed since 12 December 2026

| Item | founder/competitors.csv | 27 Dec 2026 | Source |
|---|---|---|---|
| TickTick Premium, yearly | $35.99/yr | **$49.99/yr** | TickTick App Store listing (IAP "Annual TickTick Premium $49.99"); TickTick Premium page ("US$49.99/Year") |
| TickTick Premium, monthly | $3.99/mo | **$4.99/mo** | TickTick App Store listing (IAP "Monthly TickTick Premium $4.99") |
| TickTick ratings | 4.9 (47K) | 4.9 (48K) | TickTick App Store listing |

TimeAlign prices, free plan and rating (4.1, 26 ratings) are unchanged. The TimeAlign listing has a new name and URL (see S3).

The page's FAQ says the facts come from "TickTick’s App Store listing and Premium page, TimeAlign’s App Store listing and our own competitor research" (S1–S4), because a few lines rest on S4 only.

## Sources

- **S1. TickTick on the US App Store**: https://apps.apple.com/us/app/ticktick-to-do-list-calendar/id626144601 (checked 27 Dec 2026; the CSV links the same app, id626144601)
- **S2. TickTick Premium page**: https://ticktick.com/about/upgrade (checked 27 Dec 2026)
- **S3. TimeAlign on the US App Store**: https://apps.apple.com/us/app/timealign-plan-track-align/id6448807385 (checked 27 Dec 2026; the app is now called "TimeAlign: Plan Track Align", and the old `timealign-track-manage-time` URL in the CSV redirects here with a 301)
- **S4. founder/competitors.md / founder/competitors.csv** (12 Dec 2026)
- **P1. README.md** on main (8023ba6): what Perseveo builds today
- **P2. founder/features.md**: confirms paid plans (Plus/RevenueCat) and AI are not built

## Claim → source

### TickTick

| Claim on the page | Source |
|---|---|
| Premium $49.99/yr or $4.99/mo (US) | S1 (in-app purchases), S2 ("US$49.99/Year") |
| Has a free plan | S2 (Free column) |
| Pomo timer on the free plan | S1 ("Pomo Timer"); S4 ("free tier incl. Pomodoro + habits"); S2 does not list it among Premium features |
| Habits: 5 free, 299 on Premium | S2 ("Habit Count 5 / 299") |
| Calendar view, basic on the free plan; more calendar views on Premium | S2 ("Calendar View Basic / Unlimited", "Multiple Calendar Views") |
| Task reminders free; email reminders on Premium | S2 ("Task Reminders" free; "Email Reminder" Premium) |
| Task duration and more lists on Premium | S2 ("Task Duration"; "299 Lists, 999 Tasks per list") |
| Countdowns | S2 ("Countdown Count 5 / 299"); S1 subtitle "Task remind, planner, countdown" |
| Built around tasks and lists, not one goal | S4 ("Direct (feature match, not goal-centred)") |
| Booking a goal into weekly blocks: not described | Not found on S1 or S2 (stated as "not described", not as absent) |
| Recovery when a block slips: not described | Not found on S1 or S2 |
| Platforms: iPhone, iPad, Apple Watch, Android, web and desktop | S1 (iPhone, iPad, Apple Watch compatibility); S4 ("iOS, Android, web, desktop"). Mac and Windows are not named separately because neither source names them, so the page says "desktop" |
| "Well rated by a lot of people": 4.9 stars from about 48,000 ratings (US App Store) | S1 (4.9 out of 5, 48K ratings) |

### TimeAlign

| Claim on the page | Source |
|---|---|
| $47.99/yr or $7.99/mo; Pro $59.99/yr; Pro Student $34.99/yr | S3 (in-app purchases); S4 (same figures) |
| Free plan: one calendar, up to three active goals | S3 (free plan: core planning and tracking, one calendar, up to three active goals); S4 |
| Goals and life areas connected to calendar time; Apple and Google Calendar in one timeline | S3 ("Connect goals and Life Areas to calendar time. Bring Apple Calendar and Google Calendar into one timeline.") |
| A deadline is not described | Not found on S3 |
| Tracking timer, widgets and Live Activities; no focus/Pomodoro timer described | S3 ("Start a timer in the app. Use widgets and Live Activities…"); S4 ("Store listing describes no focus/Pomodoro timer or block reminders") |
| Block reminders not described | S3; S4 (same line) |
| AI Clarity Coach (Pro) can suggest next steps and schedule adjustments | S3 ("Ask AI Clarity Coach… It can suggest next steps and schedule adjustments"; AI Coach listed under Pro) |
| Planned vs lived time, Alignment Score, weekly feedback | S3 ("Compare planned time with lived time… Alignment Score and weekly feedback") |
| Apple Watch and Apple Health on Pro | S3 (Pro unlocks Apple Watch, Apple Health sync) |
| Habits not described | Not found on S3 |
| Platforms: iPhone and iPad (Apple Watch on Pro) | S3 ("Compatible with iPhone, iPad, and iPod touch"; Apple Watch under Pro); S4 ("Android not confirmed"). The page never states that TimeAlign lacks Android or web |

### Perseveo (what main builds today)

| Claim on the page | Source |
|---|---|
| Guided setup asks what you want to finish and by when; books weekly time blocks and warns about clashes | P1, "Guided setup"; docs/PROJECTS.md "Overlaps only warn here" (`createPlanFromWizard(allowOverlaps: true)`). README.md says "do not clash", which is out of date |
| Reminder 15 minutes before each block and at its start, with Start focus (iOS and Android) | P1 intro and "Projects notifications" |
| Focus timer on the block, 50/10 by default | P1, "Focus timer" |
| Recovery: Move it, Do 10 minutes now, Let it go; lighter plan after two slipped sessions in a row | P1, "Plans change" and "Bad-day kit" |
| Habits linked to the goal they serve | P1, "Habits linked to goals" |
| iOS, Android and web | P1 intro |
| Free; small ads on iOS and Android, none on the web; no paid plan | P1 intro and "Advertising (AdMob)"; P2 (paid plan not built) |
| No AI features today | P1 ("paid plans and AI are not built yet"); P2 |

No Perseveo price, Pro feature or AI claim appears on the page.
