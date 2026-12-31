# Google Play: store listing draft

> **Live:** https://play.google.com/store/apps/details?id=ro.csm.perseveo
> (package `ro.csm.perseveo`). Link it without extra query parameters such
> as `&pli=1`. The website links it with Google's official badge
> (`web-app/lib/stores.ts`).

Play Console → *Grow users → Store presence → Main store listing*. Developer:
VV Software, contact vvsoftware2022@gmail.com. Limits: name 30,
short description 80, full description 4000 characters.

Release A (local main d94aea2): the guided setup, block reminders with
"Start focus", the focus timer, the Today / Week / Goals screens, the
"plans change" sheet, habits linked to goals and Export my plan. **No
purchases and no AI yet**: never present a paid plan or AI as available.
The only Pro mention allowed is the one the setup's last screen makes
("Coming with Pro", no price, "Everything you set up today stays free").
The free version shows ads: say so.

## App name (8/30)

```
Perseveo
```

## Short description (77/80)

```
Pick one goal, book the time, get a nudge and focus. Finish what you started.
```

## Full description (~3,500/4,000)

```
Perseveo helps you finish one goal. Not a hundred habits, not a to-do list that keeps growing: one thing you want to get done, a plan for it and time in your week to work on it.

🧭 SET UP YOUR GOAL IN A FEW MINUTES
• Say what you want to finish and by when
• Tell the app what usually gets in the way and what would help (pick from a short list; a note is optional)
• Choose the days, the part of the day and how long. Perseveo books your work blocks without clashing with anything you already planned
• Get three first steps to start from, and edit them as you like
• Leave with your first week booked

🔔 A NUDGE BEFORE, A BUTTON AT THE START
• A reminder 15 minutes before each block, so you can wrap up what you are doing
• A reminder when the block starts, with a "Start focus" button that opens the timer
• On Android, reminders use exact alarms when you allow them, so they arrive on time

⏱️ A FOCUS TIMER FOR EACH BLOCK
• Start, pause, finish early or stop: the timer keeps going even if the app is closed
• Optional: your phone goes on Do Not Disturb while a session runs, and comes back after
• A notification when the block is done
• Focus for at least half the block (and at least 10 minutes) and the block counts as attended
• A home-screen widget shows the countdown, or your next block

📅 YOUR WEEK AT A GLANCE
• Today: your next block, the tasks due and today's habits
• Week: every work block of the week, coloured per project, with your deadlines
• Goals: your projects, goals, plans and time blocks

🌱 PLANS CHANGE, AND THAT'S FINE
When a block goes by without you, Perseveo doesn't scold you. The next time you open the app it asks what would help with that block now:
• Move it to one of three free slots this week
• Do 10 minutes now
• Let it go
No streak to lose and no "failed" days.

✅ HABITS THAT SERVE YOUR GOAL
• Link habits to a goal, with the schedule that fits: every day, chosen weekdays, every few days or a number of times per week
• Check them off on Today or from the home-screen widget
• When a goal is done, its habits are archived for you

📦 YOUR PLAN IS YOURS
• Works offline; sign in with email, Google or Apple and your plan syncs to your account in the background
• Export my plan: a JSON file and a readable Markdown file, built on your phone and shared wherever you choose
• Delete your account and all its data from the app at any time (Profile → Delete account)

🔒 PRIVACY
• Calendar: Perseveo doesn't access your calendar. It never reads, writes or stores your calendar events.
• Ads: Google AdMob may use your device's advertising ID and IP address to show and measure ads. In the EU/UK you choose before any ad is shown and can change it in Settings → Privacy. You can delete or reset your advertising ID in Android settings (Privacy → Ads) at any time.
• Analytics: usage stats (PostHog, EU) are linked to a random account id, never to your email or what you type. Turn them off in Settings → Privacy.
• We don't sell your data, and your goals, habits and answers are never shared with advertisers.
Full policy: https://perseveo.csmf.ro/privacy

Perseveo is free. The free version shows a few small, clearly labelled banner ads on a few screens, never while a focus session runs. In the EU/UK you choose how ads use your data before any ad is shown. Pro features are coming later; everything you set up stays free.

One goal, one block at a time. 🌱
```

> Check the recurrence list against README *Recurrence types* and the ad
> placements against README *Where ads appear* before publishing.

## With Perseveo Plus (use once the subscriptions are live)

Perseveo Plus (docs/PLUS.md) ships behind `FF_PAYWALL`. **Until the
subscriptions are live in the store and the flag is on, keep the text
above.** Then replace the last "Perseveo is free…" paragraph of the full
description with:

```
Perseveo is free to use for one project, with a few small, clearly labelled banner ads on a few screens, never while a focus session runs. Perseveo Plus adds unlimited projects, no ads, every home-screen widget and the Pomodoro widget: monthly or yearly, with a 2-week free trial. Prices are shown in the app and may vary by country. Plus renews automatically unless cancelled at least 24 hours before the end of the period; manage or cancel any time in your store account.
```

Also: Play Console → *Monetize → Products → Subscriptions* must list the two subscriptions (docs/PLUS.md checklist), and the store listing's "Contains in-app purchases" label appears on its own once they are active. Don't put prices in the listing text: Play shows the local price.

## Privacy paragraph

The "🔒 PRIVACY" block of the full description above (issue #60) answers
the two questions buyers asked: what happens to calendar data and whether
ads track them. It matches the in-app screen (Settings → Privacy → Your
privacy) and the policy (sections 4, 5 and 8 of
`https://perseveo.csmf.ro/privacy`). Keep the three in step:

- **Calendar**: the app has no calendar permission and no calendar code.
  Calendar sync (issue #62) is not built; don't mention it in the listing
  until it ships, and update this block, the policy and the Data safety
  form when it does.
- **Ads**: what AdMob may collect, the consent form in the EU/UK
  (re-opened from Settings → Privacy → Ad privacy choices), and the
  Android advertising ID reset/delete.
- **Analytics**: PostHog EU, off switch in Settings → Privacy.

## Category and tags

- App category: **Productivity** (Productivity avoids the extra health-app
  declarations).
- Tags: Productivity, Planner / To-do list, Habit tracker, Time management
  (pick what Play offers).

## Contact details

- Email: `vvsoftware2022@gmail.com` (required, shown publicly)
- Website: the developer site (must match where `app-ads.txt` will live; see
  the app-ads.txt task)
- Privacy policy: `https://perseveo.csmf.ro/privacy` (live; section 4
  what ads track and how to turn it off, section 5 PostHog, section 8 the
  calendar, section 10 names the web deletion page).
  `https://csmf.ro/perseveo/privacy` still works too.
- Terms of Service: `https://perseveo.csmf.ro/terms` (*live after merge*).
  Play has no Terms field; link it from the website (the footer does) and,
  optionally, add `Terms of Service: https://perseveo.csmf.ro/terms` at the
  end of the full description.
- Data deletion (App content → Data safety → Delete account URL):
  `https://perseveo.csmf.ro/delete-account` (live; see
  [play-data-safety.md](play-data-safety.md)).

## Graphics (to prepare)

- App icon 512×512 PNG (from `assets/` / the launcher icon)
- Feature graphic 1024×500: ready, [`feature-graphic.png`](feature-graphic.png)
  (RGB PNG, no alpha), built from the icon vector art in
  [`feature-graphic.svg`](feature-graphic.svg) (Fredoka 600 + Nunito)
- Phone screenshots: the Release A set (wizard result, start reminder,
  focus timer, week view, missed-block sheet). Captions:
  [`screenshot-captions.md`](screenshot-captions.md). Take them from a test
  account; avoid personal data.

## App access

Sign-in is required, so reviewers need credentials. In *App content → App
access* choose *All or some functionality is restricted* and add:

- Name: `Reviewer account`
- Username: a dedicated test email account you create in the app (confirm the
  email first)
- Password: its password (stored only in Play Console and your password manager)
- Notes: `Sign in with email and password on the login screen. Google and
  Apple sign-in are optional alternatives. A new account opens the guided
  setup; an account that already has a project goes to Today.`

## Alpha release notes (en-US, ≤500)

```
Perseveo now helps you finish one goal. Please try: the guided setup on a new account, the reminder 15 minutes before a block and the "Start focus" button at its start, the focus timer (also with the app closed) and its widget, the Week tab, and the sheet that appears when a block went by. Export my plan (Profile → Settings → Your data) should open the share sheet. Tell us what breaks or feels confusing!
```
