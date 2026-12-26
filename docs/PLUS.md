# Perseveo Plus

The paid plan (GitHub #61). Pro (AI) stays on hold: `Plan.pro` exists but
nothing maps to it.

## Plans

| | Free | Plus |
|---|---|---|
| Active projects | **1** | Unlimited |
| Ads (AdMob banners, never on the focus timer) | Yes | **No** |
| Home-screen widgets | Locked preview (only in builds that can sell Plus, see below) | All widgets + the Pomodoro widget |
| Everything else (guided setup, reminders, focus timer, week view, habits, export) | Yes | Yes |

Plus is an **auto-renewable subscription**, not a one-time buy:

| Package | Price (set in the stores) | Trial |
|---|---|---|
| Monthly | USD 2.99 / EUR 2.99 | 2 weeks free |
| Yearly | USD 29.99 / EUR 29.99 | 2 weeks free |

Other countries use the stores' price tiers. No founding price. The app
never hard-codes a price: the paywall shows the store-localised price from
RevenueCat, and the yearly saving is computed from the two prices
(`PlusOffering.annualSavingPercent`; 29.99 vs 12 × 2.99 → "Save 16%").

## Rules

- **Plus = the RevenueCat entitlement `plus` is active**, trial included.
  Renewals, expiry, the end of the trial and purchases on another device
  arrive through the SDK's customer-info listener and update the app live.
- **Identity**: the RevenueCat app user id is the **Supabase user id**
  (`configure(appUserID)` + `logIn` on sign-in or a restored session,
  `logOut` on sign-out and after account deletion; both end in
  `SignedOut`). No email, name or other attribute is ever sent, and device
  identifiers are only collected when set by hand
  (`DeviceIdentifierCollectionMode.manualOnly`; the app sets none).
- **Offline start**: the last known state per account is cached on the
  device (`PlusStatusCache`, hive box `plus_status`), so a subscriber stays
  on Plus while RevenueCat can't be reached. A cached Plus period counts
  until 3 days after its end date (a renewal the device hasn't seen yet);
  after that it reads as free until RevenueCat answers.
- **The free limit** (one active = not archived project): with one active
  project a free account can't create another (Projects tab "New project"
  button and empty state, the guided setup opened from "New project") or
  unarchive one (project menu, the "Archived" banner). It sees the Plus
  offer sheet instead ("One project at a time on the free plan"), which
  leads to the paywall. A free account with **no** active project may
  create one or unarchive one.
- **Existing users with several projects keep them all.** Nothing is ever
  deleted, hidden or made read-only: every project stays listed, viewable,
  editable and archivable, with its goals, blocks, reminders and widgets.
  The account just can't add or unarchive another project until it is back
  under the limit (e.g. after archiving) or on Plus. The same applies when
  Plus ends: the extra projects stay.
- **Nobody is limited without a way to upgrade**: the limit and the Plus
  offers apply only when `FeatureFlags.paywall` is on **and** the build can
  sell Plus (iOS/Android with the platform's RevenueCat key). Web builds and
  builds without a key are free without the limit
  (`Entitlements.freeWithoutPlus`). An active Plus subscription always hides
  ads, whatever the flag.
- **Home-screen widgets** (docs/WIDGETS.md "Plus gate"): the same rule.
  The app writes `widgetsLocked` into the widget snapshot: **true only when
  the build can sell Plus (`FF_PAYWALL` on AND purchases available) AND the
  account is not on Plus (trial included)**; signed out counts as not on
  Plus. Otherwise every widget renders normally, so free users of today's
  builds (flag off), builds without a key and the web never see a lock they
  can't act on. A missing field (older snapshot, right after an update)
  means not locked. Locked widgets show a dimmed sample, a lock and "Unlock
  with Plus", and open `perseveo://plus?widget=<kind>`. The flag is
  rewritten on every entitlement change, sign-in, sign-out and app start,
  and a change redraws every widget at once (no grandfathering). Includes
  the Plus-only **Pomodoro widget**.
- **Web**: free plan, no purchases; the paywall says Plus is available in
  the iOS and Android apps. (A web user who subscribed on a phone is not
  recognised on the web; the web has no ads, and no limit is enforced
  there.)
- **The rewarded "day pass"** (`DayPassStore`, behind
  `FeatureFlags.rewardedAds`) is unchanged: a future Plus-only feature checks
  `entitlements.plan != Plan.free || dayPassStore.isUnlocked(feature)`.

## Entry points

- A locked home-screen widget: any tap opens `perseveo://plus?widget=<kind>`
  (`source: link`, plus `widget_locked_tap`).

| Where | What |
|---|---|
| Settings › Perseveo Plus | Opens the paywall ("buy any time"). When subscribed: "Active" / "Free trial active" and **Manage subscription** (RevenueCat's management URL, else the App Store / Google Play subscriptions page). Shown with the flag on, and always for a subscriber. |
| Second project | The offer sheet of the free limit → paywall (`source: project_limit`). |
| Week-three offer | Once, on the Today tab, when a free account has kept blocks in **three different weeks** (Monday–Sunday, attended marks up to today) and RevenueCat has answered (never offered to a subscriber whose plan isn't known yet). "See Perseveo Plus" → paywall, "Not now" closes it for good. |
| `/plus`, deep link `perseveo://plus` | The paywall (`source: link`), e.g. from a locked home-screen widget (the widget task). |

**Week-three offer storage: local, per account** (`WeekThreeOfferStore`,
hive box `plus_offer`, keyed by the Supabase user id). The trigger itself
uses the synced attended marks, so it fires on whichever device the user
opens first. Syncing the "shown" flag would need a new `kind` in the
server's `plan_prompts` check constraint (a migration and a backend
deploy); the task asks for no backend change, and the cost of local storage
is at most one extra showing on a second device or after a reinstall. If
that ever matters, add a `plus_offer` kind to `plan_prompts` and store it
like the bad-day kit's prompts.

## The paywall (`/plus`)

`lib/features/plus/ui/paywall_screen.dart`. Calm, light and dark, scrolls on
small phones, never shows ads.

- What Plus gives: unlimited projects, no ads, every home-screen widget, the
  Pomodoro widget.
- Both packages (yearly preselected) with RevenueCat's `priceString` and
  "/ year" or "/ month"; "Save N%" on yearly when both prices share a
  currency.
- The trial line ("2 weeks free, then $29.99 / year") and the button
  "Start 2 weeks free" only when the product has a free introductory offer
  **this account may use**: iOS asks RevenueCat's
  `checkTrialOrIntroductoryPriceEligibility` (unknown counts as eligible,
  ineligible hides it); Google Play only returns offers the account may use
  (`defaultOption.freePhase`). Otherwise the button says "Subscribe".
- States: loading, prices, could not load (retry), purchasing (busy),
  completed ("Welcome to Perseveo Plus" and the subscribed card), cancelled
  (silent), failed (a calm message; "pending approval" for Ask to Buy /
  pending payments), restore (restored / nothing found / failed),
  subscribed (plan, trial or renewal date, Manage subscription), "not
  available in this build" (no key) and the web note.
- Apple's auto-renewal wording for the selected package (title, price,
  period, trial conversion, charge at confirmation, renewal unless cancelled
  24 h before the end, where to cancel), **Restore purchases**, and links to
  the **Terms of Use** (https://perseveo.csmf.ro/terms) and **Privacy
  Policy** (https://perseveo.csmf.ro/privacy).

## FeatureFlags.paywall: stays OFF by default (recommended)

The flag stays **off** in code until the store products exist. Reasons:

1. With the flag on and no products, a build with a key would show the free
   limit and a paywall that can't load prices (RevenueCat returns no
   offering): users blocked with nothing to buy.
2. App Review checks that every In-App Purchase in the binary is reviewable
   (Guideline 2.1) and that the IAP products are submitted with the build
   that uses them; turning it on is a release decision.
3. No code change is needed to turn it on: the release workflow passes
   `--dart-define=FF_PAYWALL=${{ vars.FF_PAYWALL }}`, so Cosmin sets the
   repository variable `FF_PAYWALL=true` when the products and keys are in
   place (checklist step 8). An unset variable keeps it off.

Even if the flag were on in a build without a key, nobody would be limited
(see Rules), so the risk of the flag alone is small.

## Identifiers (one place: `lib/features/plus/plus_constants.dart`)

| What | Value |
|---|---|
| RevenueCat entitlement | `plus` |
| RevenueCat offering | `default` (falls back to the offering marked current) |
| Packages | `$rc_monthly` (Monthly) and `$rc_annual` (Annual), RevenueCat's standard package types |
| App Store products | `perseveo_plus_monthly`, `perseveo_plus_yearly` in the subscription group **Perseveo Plus** |
| Google Play subscriptions | `perseveo_plus_monthly` (base plan `monthly`), `perseveo_plus_yearly` (base plan `yearly`), each with the offer `free-trial-2w`. RevenueCat lists them as `perseveo_plus_monthly:monthly` and `perseveo_plus_yearly:yearly` |

The product ids fit both stores' rules (App Store: letters, digits,
underscores and periods, unique per account and never reusable; Play
subscription ids: lowercase letters, digits, underscores and periods,
starting with a letter or digit; base plan and offer ids: lowercase
letters, digits and hyphens). Using the same names in both stores keeps
RevenueCat and the docs simple.

## Analytics

`paywall_shown` (source), `purchase_started`, `purchase_completed`
(package, trial yes/no), `purchase_cancelled`, `purchase_failed` (code),
`restore_completed` (plus yes/no). No prices, currencies, product or
transaction ids, no text. See docs/ANALYTICS.md.

## Code map

| File | What |
|---|---|
| `lib/core/config/env.dart` | `revenueCatIosKey` / `revenueCatAndroidKey` from `--dart-define=REVENUECAT_IOS_KEY` / `REVENUECAT_ANDROID_KEY` (never committed) |
| `lib/core/config/feature_flags.dart` | `FeatureFlags.paywall` (`FF_PAYWALL`) |
| `lib/features/plus/plus_constants.dart` | `PlusIds` (entitlement, offering, packages, product ids), `PlusLinks` (store management pages) |
| `lib/features/plus/plus_models.dart` | `PlusCustomer`, `PlusPackage`, `PlusOffering` (+ yearly saving), `PurchaseOutcome`, `PurchasesException` |
| `lib/features/plus/purchases_service.dart` | `PurchasesService` interface, `NoopPurchasesService`, `purchasesServiceProvider` |
| `lib/features/plus/revenuecat_purchases_service.dart` | iOS/Android: RevenueCat (`purchases_flutter`), the only file that imports the SDK; mapping of customer info, prices, trials and error codes |
| `lib/features/plus/purchases_service_stub.dart` | Web: the no-op service |
| `lib/features/plus/fake_purchases_service.dart` | Scriptable fake for tests, `samplePlusOffering` |
| `lib/features/plus/plus_status.dart` | `PlusController` (follows auth → logIn/logOut, listener, cache), `PlusStatusCache`, `plusControllerProvider` |
| `lib/features/plus/plus_bootstrap.dart` | Keeps the controller alive for the app run (`main.dart`) |
| `lib/features/entitlements/entitlements.dart` | `Entitlements.free` / `.plus` / `.freeWithoutPlus`, `entitlementsFor`, `entitlementsProvider`, `plusOfferedProvider` |
| `lib/features/plus/project_limit.dart` | `ensureCanAddActiveProject` + `PlusLimitSheet` (used by the Projects tab, the project menu and the Archived banner) |
| `lib/features/plus/week_three_offer.dart` | `keptBlockWeeks`, `weekThreeOfferDue`, `WeekThreeOfferStore`, `WeekThreeOfferHost` (wraps the Today tab) |
| `lib/features/plus/ui/paywall_screen.dart` | The paywall (`/plus`) |
| `lib/features/plus/ui/plus_settings_section.dart` | Settings › Perseveo Plus / Manage subscription |
| `lib/features/widgets_bridge/widget_links.dart` | `perseveo://plus` → `/plus?from=link` |
| `.github/workflows/release.yml` | Passes `REVENUECAT_ANDROID_KEY` / `REVENUECAT_IOS_KEY` (secrets) and `FF_PAYWALL` (variable) to the release builds |

Tests: `test/features/plus/` (entitlement mapping with the fake service:
free / plus / trial / expired / offline cache / listener / logIn-logOut;
the one-project gate including users with several projects; the paywall
states; the week-three trigger with a fake clock; ads hidden for Plus; the
entry points and the deep link).

## Run locally

```sh
flutter run                                     # no key: free plan, "not available in this build"
flutter run --dart-define=FF_PAYWALL=true       # the Settings entry and the paywall's "not available" state
flutter run --dart-define=FF_PAYWALL=true \
  --dart-define=REVENUECAT_ANDROID_KEY=goog_... # sandbox purchases (after the setup below)
```

Sandbox testing: iOS with a Sandbox Apple Account (Settings › App Store ›
Sandbox Account) on a TestFlight or Xcode build; Android with a license
tester (Play Console › Settings › License testing) on a build installed from
a testing track. Sandbox renewals are fast (a month ≈ 5 minutes), so trial,
renewal, cancel and expiry can be watched in the app (the listener updates
it). Restore: delete and reinstall, sign in, Settings › Perseveo Plus ›
Restore purchases.

## Setup checklist for Cosmin (final steps)

Nothing here costs money (RevenueCat is free up to $2.5k monthly tracked
revenue; Apple and Google take their commission from sales only). Do the
steps in order; the app needs no code change.

1. **Agreements and tax** (prerequisite for paid apps)
   - App Store Connect › Business: accept the **Paid Applications
     Agreement**, add bank account and tax forms.
   - Play Console › Settings › Payments profile: link a payments profile
     (merchant account).
2. **App Store Connect: subscriptions** (Perseveo › Monetization ›
   Subscriptions)
   1. Create the subscription group **Perseveo Plus** (localization: display
      name "Perseveo Plus").
   2. Add two auto-renewable subscriptions:
      - Reference name "Plus Monthly", product id `perseveo_plus_monthly`,
        duration **1 month**.
      - Reference name "Plus Yearly", product id `perseveo_plus_yearly`,
        duration **1 year**.
      Give both the same level (one level: users switch between them as a
      crossgrade).
   3. Prices: Subscription Prices › Add: base country **United States,
      USD 2.99** (monthly) / **USD 29.99** (yearly); then edit **the euro
      countries to EUR 2.99 / EUR 29.99** (Apple's automatic conversion
      won't land on .99 exactly); keep the other countries at Apple's
      equalised tiers (or adjust any you care about).
   4. Introductory offer on **each** product: Subscription Prices ›
      Introductory Offers › Create: all countries, type **Free**, duration
      **2 weeks**, start now, no end date.
   5. Localization (English, plus any listing languages): display name
      ("Perseveo Plus Monthly" / "Perseveo Plus Yearly") and description
      ("Unlimited projects, no ads, every widget").
   6. Review information: a screenshot of the Plus screen (`/plus`) from a
      sandbox build, and the review note from
      docs/store/app-store-listing.md "With Perseveo Plus".
   7. App Store Connect › Users and Access › Integrations › **In-App
      Purchase**: generate an **In-App Purchase key** (.p8), note the Key
      ID and the Issuer ID. Keep the .p8 file safe; it is uploaded to
      RevenueCat only (step 4), never to the repo.
3. **Play Console: subscriptions** (Perseveo › Monetize with Play ›
   Products › Subscriptions). A build containing the billing library must be
   on a track first: upload any build of this PR's version to internal
   testing if Play asks.
   1. Create subscription `perseveo_plus_monthly` (name "Perseveo Plus
      Monthly"), base plan id `monthly`, **auto-renewing, 1 month**, price
      **USD 2.99**, then set the **euro countries to EUR 2.99** (Play's
      conversion otherwise rounds differently); keep the others from Play's
      template or adjust. Activate the base plan.
   2. Add an offer on that base plan: offer id `free-trial-2w`,
      eligibility **New customer acquisition › Never had any subscription**
      (or "never had this subscription"), phase **Free trial, 2 weeks**.
      Activate it.
   3. Same for `perseveo_plus_yearly` with base plan id `yearly`,
      **1 year**, **USD 29.99 / EUR 29.99**, offer `free-trial-2w`.
   4. Google Cloud: create a **service account** for RevenueCat with the
      roles RevenueCat's guide lists, and invite it in Play Console › Users
      and permissions with **View financial data** and **Manage orders and
      subscriptions** for Perseveo. Download its JSON key (to RevenueCat
      only, never to the repo). It can take up to 36 hours before Google
      accepts the credentials.
   5. (Recommended) Play Console › Monetization setup › **Real-time
      developer notifications**: use the Pub/Sub topic RevenueCat shows in
      its Google Play app settings.
   6. Play Console › Settings › **License testing**: add the tester Google
      accounts for sandbox purchases.
4. **RevenueCat** (app.revenuecat.com, free account)
   1. Create the project **Perseveo**.
   2. Add an **App Store** app: bundle id `ro.csm.perseveo`; upload the
      **In-App Purchase key** (.p8, Key ID, Issuer ID) from step 2.7; add the
      App Store Connect **App-Specific Shared Secret** if RevenueCat asks.
   3. Add a **Google Play** app: package `ro.csm.perseveo`; upload the
      **service account JSON** from step 3.4.
   4. Products: import (or add) `perseveo_plus_monthly`,
      `perseveo_plus_yearly` (App Store) and
      `perseveo_plus_monthly:monthly`, `perseveo_plus_yearly:yearly`
      (Play).
   5. Entitlements › New: identifier **`plus`**, attach all four products.
   6. Offerings › New: identifier **`default`**, mark it **Current**; add
      the package **Monthly** (`$rc_monthly`) with both monthly products and
      **Annual** (`$rc_annual`) with both yearly products.
   7. Project settings › API keys: copy the **public** app-specific keys
      (`appl_…` for iOS, `goog_…` for Android). Never use a secret key in
      the app.
5. **GitHub secrets** (repo Settings › Secrets and variables › Actions ›
   Secrets): `REVENUECAT_IOS_KEY` = the `appl_…` key,
   `REVENUECAT_ANDROID_KEY` = the `goog_…` key. The release workflow
   already passes them (`--dart-define=REVENUECAT_IOS_KEY=…` in the iOS
   build, `--dart-define=REVENUECAT_ANDROID_KEY=…` in the Android build); a
   missing secret gives an empty value, which means no purchases.
6. **Store privacy answers**: add *Purchases → Purchase History*
   (App Store) and *Financial info → Purchase history* (Play) as written in
   docs/store/app-store-privacy.md and docs/store/play-data-safety.md.
   The website privacy policy and terms (RevenueCat, subscriptions section)
   are a separate task.
7. **Sandbox test** a build with the keys (`FF_PAYWALL=true` locally or a
   testing-track build after step 8): buy monthly and yearly (trial
   starts), cancel in the store (Plus lasts until the period ends), let it
   expire (back to free, extra projects stay), restore on a reinstall.
8. **Turn it on**: repo Settings › Secrets and variables › Actions ›
   **Variables**: `FF_PAYWALL` = `true`. Cut the release; on iOS submit the
   two subscriptions **with** that app version (App Store Connect › the
   version › In-App Purchases and Subscriptions › select both). Then switch
   the listing texts to the "With Perseveo Plus" versions in
   docs/store/app-store-listing.md and docs/store/play-listing.md, and
   merge the website plans PR.
