# App Store: listing draft

> **Live:** https://apps.apple.com/app/perseveo/id6840350118 (Apple ID /
> app id `6840350118`). Use this region-less URL in links (no `/ro/` or
> `/us/`): Apple opens each visitor's own storefront. The website links it
> with Apple's official badge and the Smart App Banner
> (`web-app/lib/stores.ts`).

App Store Connect → the app → *App Store* tab (version page) and *App
Information*. Not needed for internal TestFlight, but drafted now. Limits:
name 30, subtitle 30, promotional text 170, description 4000, keywords 100.

Release A (local main d94aea2): same rules as the Play draft
([`play-listing.md`](play-listing.md)): centred on finishing one goal, no
paid plan or AI presented as available (only the setup's "Coming with Pro"
line, no price), and the ads of the free version are stated.

## Name (8/30)

```
Perseveo
```

## Subtitle (27/30)

```
Plan it, book it, finish it
```

## Promotional text (≤170)

```
Pick one goal and Perseveo books the time for it. A nudge 15 minutes before, a Start focus button when it begins, and a kind way back when plans change.
```

## Description

Same text as the Play full description
([`play-listing.md`](play-listing.md#full-description-35004000)), with
"Google or Apple" kept, and with these three changes:

1. In "A NUDGE BEFORE, A BUTTON AT THE START", drop the Android exact-alarm
   bullet (iOS delivers scheduled notifications on time without it).
2. Replace the ads paragraph (it mentions the EU/UK consent form, which
   Play-only wording covers) with:

```
Perseveo is free. The free version shows a few small, clearly labelled banner ads on a few screens, never while a focus session runs. You decide whether the app may track you for ads; saying no still gives you the full app. Pro features are coming later; everything you set up stays free.
```

3. Replace the "🔒 PRIVACY" block with the iOS privacy paragraph below.

## With Perseveo Plus (use once the subscriptions are live)

Perseveo Plus (docs/PLUS.md) ships behind `FF_PAYWALL`. **Until the
subscriptions are approved and the flag is on, keep the description above**
(and the "no purchase in this version" review note). Then:

1. Replace the description's last "Perseveo is free…" paragraph with the
   text below. Apple requires the auto-renewal terms and working Terms of
   Use (EULA) and Privacy Policy links in the metadata (Guideline 3.1.2).
2. Review notes: replace "there is no purchase in this version" with:
   `Perseveo Plus is an auto-renewable subscription (monthly / yearly, 2-week
   free trial) that unlocks unlimited projects, no ads and every home-screen
   widget. Open it from Profile → Settings → Perseveo Plus, or by creating a
   second project. Restore purchases is on the same screen.`

```
Perseveo is free to use for one project, with a few small, clearly labelled banner ads on a few screens, never while a focus session runs. Perseveo Plus adds unlimited projects, no ads, every home-screen widget and the Pomodoro widget: monthly or yearly, with a 2-week free trial. Payment is charged to your Apple Account at confirmation of purchase (after the free trial). Plus renews automatically unless cancelled at least 24 hours before the end of the current period; your account is charged for renewal within 24 hours before that. Manage or cancel any time in your Apple Account settings.
Terms of Use: https://perseveo.csmf.ro/terms
Privacy Policy: https://perseveo.csmf.ro/privacy
```

## Privacy paragraph (issue #60)

For the description's "🔒 PRIVACY" block. Same facts as the Play block
([`play-listing.md`](play-listing.md#privacy-paragraph)), with the iPhone
tracking setting instead of the Android advertising ID. It matches the
in-app screen (Settings → Privacy → Your privacy) and the policy (sections
4, 5 and 8). Don't mention calendar sync until it ships (issue #62).

```
🔒 PRIVACY
• Calendar: Perseveo doesn't access your calendar. It never reads, writes or stores your calendar events.
• Ads: Google AdMob may use your IP address, and your advertising ID only if you allow tracking, to show and measure ads. If you don't allow it, ads are not personalised. Change it any time in iPhone Settings → Privacy & Security → Tracking; in the EU/UK you can also reopen Google's consent form from Settings → Privacy.
• Analytics: usage stats (PostHog, EU) are linked to a random account id, never to your email or what you type. Turn them off in Settings → Privacy.
• We don't sell your data, and your goals, habits and answers are never shared with advertisers.
Full policy: https://perseveo.csmf.ro/privacy
```

## Keywords (99/100)

```
goal,planner,focus,timer,time blocking,reminder,habit,productivity,schedule,routine,widget,deadline
```

## Other fields

- Primary category: **Productivity**; secondary: none (or *Lifestyle*). Not
  *Health & Fitness*: the app is a planner.
- Age rating: answer *None* everywhere → **4+** (see
  [`content-rating.md`](content-rating.md)). Ads don't change it.
- Support URL (required): `https://perseveo.csmf.ro/support` (*live after
  the deploy task*): contact email, reply time and a short FAQ.
- Marketing URL: `https://perseveo.csmf.ro/` (*live after the deploy
  task*): the short landing page, with links to Support, Privacy and Delete
  account.
- Privacy policy URL: `https://perseveo.csmf.ro/privacy` (live;
  `https://csmf.ro/perseveo/privacy` still works too).
- Terms of Service: `https://perseveo.csmf.ro/terms` (*live after merge*).
  Section 7 contains Apple's minimum Licensed Application EULA terms. App
  Store Connect has no Terms URL field: either keep Apple's standard EULA
  (the default) and add a line at the end of the description, e.g.
  `Terms of Service: https://perseveo.csmf.ro/terms`, or set it as a custom
  EULA (App Information → License Agreement → Edit). A Terms link is
  required in the description/metadata once auto-renewing subscriptions
  exist.
- Account deletion (App Review Guideline 5.1.1(v)): the in-app path
  (Profile → Delete account) is what Apple requires. The web page
  `https://perseveo.csmf.ro/delete-account` (live) is an extra: mention it
  in the review notes; the Support URL page links to it. App Store Connect
  has no separate deletion-URL field.
  People who use Sign in with Apple with "Hide My Email" may not receive
  the web page's sign-in link; the page and policy section 10 point them to
  the email fallback (vvsoftware2022@gmail.com).
- Copyright: `2026 VV Software`
- In-App Purchases: **none** in Release A. With Perseveo Plus (docs/PLUS.md,
  behind `FF_PAYWALL`): the subscription group *Perseveo Plus* with
  `perseveo_plus_monthly` and `perseveo_plus_yearly`. Submit both products
  **with the app version** that first contains the paywall (each needs a
  review screenshot of the Plus screen and a review note). Never submit a
  build that has the products attached but the flag off, or the reverse
  (Guideline 2.1 / 3.1.1).
- Sign-in information for App Review: the same reviewer email account as for
  Play (*App Review Information → Sign-in required*).
- Review notes: `Sign in with email/password (account provided) or Sign in with
  Apple. A new account opens a short guided setup that creates one goal and
  books its first week; an account that already has a project opens on
  Today. Ads are Google AdMob banners on the Today screen, a habit's
  details, the Week tab, a goal's screen and the summary after a focus
  session (free version; never during a focus session); the ATT prompt appears after the Google consent
  form. The "Coming with Pro" card at the end of the setup only announces
  future features: there is no purchase in this version. Account deletion:
  Profile (the person icon at the top of Today) → Delete account, or on the
  web at https://perseveo.csmf.ro/delete-account. Shortcuts: the app adds
  "Start focus" and "End focus" actions (App Intents) so users can pair a
  focus session with their own "Set Focus" shortcut; the app itself never
  changes Focus.`

## Product page header and search results assets

Optional creative assets, shown on iOS / iPadOS 27 and later. Sources and
PNGs: [`ios/`](ios/). Upload copies:
`~/Documents/perseveo-screenshots/store/ios/app-store-header/`. Specs from
[Creative assets specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications)
and [Asset best practices](https://developer.apple.com/app-store/asset-best-practices/):

| Asset | File | Apple spec |
|---|---|---|
| Product Page Header | `product-page-header-3840x1646.png` | 21:9, exactly 3840 × 1646, **PNG only**, art safe area 1646 × 661 at x 1097, y 493 |
| Search Results | `search-results-3840x2560.png` (`search-results-1920x1280.png` is a spare) | 3:2, 1920 × 1280 to 3840 × 2560, JPEG or PNG, art safe area (max size) 2168 × 1030 at x 836, y 765 |

All images: no alpha channel or transparency (these files are RGB, no alpha).
The mark, the name and the tagline sit inside the safe area; outside it there
is only sky. The text is in English only; Apple asks to localise any text
for every language the app supports, and the app has English only.

Where: App Store Connect → Apps → Perseveo → the iOS version (sidebar) →
*Product Page Information* → **Header and Search Results** tab → *Header* /
*Search Results* → drag the PNG into the well → submit with the version.
They can also be sent on their own later through *Asset Library*. Apple's
alternative is one *Universal* asset (16:9, 5244 × 2950, PNG) for both
places; not made. If no search asset is set, the search result shows the
screenshots.

## TestFlight "What to Test" (internal)

```
Perseveo now helps you finish one goal. Please try: the guided setup on a new account, the reminder 15 minutes before a block and the "Start focus" action at its start, the focus timer (also after closing the app) and the Focus widget, the Week tab, and the sheet that appears when a block went by (Move it / Do 10 minutes now / Let it go). Export my plan (Profile → Settings → Your data) should open the share sheet.
```
