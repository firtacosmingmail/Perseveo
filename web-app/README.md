# Perseveo web (marketing, support, privacy, delete account)

A small Next.js site, separate from the Flutter app, that gives the store
listings their web addresses: **https://perseveo.csmf.ro** (its own Vercel
project, deployed from `main`; see [Deploy](#deploy-vercel)).

| Route | What it is |
|---|---|
| `/` | Landing page (App Store **Marketing URL**), built from the design (see [Landing page](#landing-page)): hero "Finish the goal you keep putting off.", How it works, four feature rows with store screenshots, trust row, FAQ, closing call to action. |
| `/support` | Support page (App Store **Support URL**): contact (vvsoftware2022@gmail.com, reply within a few days) and a short FAQ: sign-in, reminders (and Android's Alarms & reminders), export, deleting the account (app and web), Hide My Email, synced data → privacy |
| `/privacy` | The privacy policy (ported from `confirm-pages/privacy.html`, same text; section 11 names the web deletion page, section 6 RevenueCat) |
| `/terms` | Terms of Service (a template written for Perseveo, not legal advice; have it reviewed). The effective date is `TERMS_EFFECTIVE_DATE` in `lib/site.ts` (change it with every revision, to the day it goes live; the plans revision says 26 December 2026, set it to the deploy day on merge) |
| `/delete-account` | Step 1: enter the account's email, get a sign-in link |
| `/delete-account/callback` | Steps 2 and 3: the link lands here, the user types DELETE, the account is deleted |
| `/app-ads.txt` | AdMob seller declaration, a static file (see [app-ads.txt](#app-adstxt-admob)) |

Every page has the shared header (`components/SiteHeader.tsx`: logo, How it
works · Features · Plans · FAQ · "Get the app — free", a no-JS menu on phones) and
footer (`components/SiteFooter.tsx`: Support · Privacy · Terms · Delete
account · Cookie settings (only with a PostHog key) · © 2026 VV Software),
both rendered by `app/layout.tsx`.

## Landing page

Source: the design **"Perseveo landing page.html"** (Google Drive,
`Work/projects/Perseveo/web/`, desktop 1440 and phone 390 boards), and the
checklist next to it ("best practices and visibility checklist"). The design
file is a self-unpacking bundle; its screenshots were extracted to
`public/screens/*.webp` (640×1390) and its fonts are the same Fredoka/Nunito
that `next/font` self-hosts.

| Part | Where |
|---|---|
| Page and sections | `app/page.tsx` |
| Copy (steps, features, trust, FAQ) | `lib/landing.ts` (the FAQ also feeds the FAQPage JSON-LD) |
| Styles (design tokens, ≤767px phone layout, dark palette, focus, reduced motion) | `app/globals.css`, "Landing page" section |
| Store badges, footer "Get the app" links, QR code, sticky install bar | `components/StoreCta.tsx`, `PlatformStores.tsx`, `StickyInstallBar.tsx`, `lib/qr.ts`, `public/badges/` |
| Store links | `lib/stores.ts` |

Facts (Cosmin, set qs-c0a91329): **two plans**. Free = one project and the
full loop, with small ads (never on the timer). Perseveo Plus = unlimited
projects, no ads, all home-screen widgets and the Pomodoro widget, from
$2.99 / €2.99 a month or $29.99 / €29.99 a year (prices vary by country; the
store shows the visitor's price), with a 2-week free trial on both Plus
plans. No AI, and no ratings, quotes or numbers we don't have (the design's
rating strip and testimonials are left out until real ones exist, with
permission).

### Plans section

`components/Pricing.tsx` (`#plans`, linked as "Plans" in the header), between
the trust row and the FAQ: Free and Plus cards (side by side on wide
screens, stacked on phones), the trial line, the price note and the store
badges, tracked as `store_link_clicked` with placement `pricing`. Copy and
prices are `PLANS`, `PRICES`, `TRIAL_LINE` and `PRICE_NOTE` in
`lib/landing.ts`; the JSON-LD `offers` (`appOffers()` in `lib/jsonld.ts`)
reads the same `PRICES`: Free (0) and Plus monthly / yearly in USD and EUR.
`/support` answers the Plus questions (what it includes, trial, cancel and
manage, restore, what happens to extra projects), `/terms` section 6 covers
subscriptions, and `/privacy` section 6 names RevenueCat. **Merging deploys
this, so merge only once the subscriptions are live in both stores.**

### Store links (live)

| Store | URL |
|---|---|
| App Store (id `6840350118`) | https://apps.apple.com/app/perseveo/id6840350118 |
| Google Play (`ro.csm.perseveo`) | https://play.google.com/store/apps/details?id=ro.csm.perseveo |

Both live in `lib/stores.ts`. The App Store URL has no country segment
(`/ro/`, `/us/`), so Apple opens each visitor's own storefront. From there:

- **Official badges** in the hero and the closing band, and in a "Get the
  app" section on `/support`: Apple's "Download on the App Store" (black,
  en-US SVG from Apple's marketing tools,
  `toolbox.marketingtools.apple.com`) and Google's "Get it on Google Play"
  (en PNG from `play.google.com/intl/en_us/badges`), unmodified, in
  `public/badges/`. CSS gives both the same visible height (52px, 48px on
  phones) with at least a quarter of that as clear space. Google's PNG has
  transparent padding around the badge, which the CSS offsets (see the
  comment above `.store-badge` in `globals.css`). To refresh the artwork,
  download it again from those pages; don't redraw or recolour it.
- iPhone sees only the App Store and Android only Google Play; computers see
  both plus a QR code (to this site, `utm_medium=qr`).
- A sticky install bar on phones, a "Get the app: App Store · Google Play"
  line in the shared footer, the Smart App Banner
  (`<meta name="apple-itunes-app" content="app-id=6840350118">`), and the
  store URLs in the JSON-LD (`sameAs`, and `downloadUrl` on the
  MobileApplication).
- Store links open in the same tab (`rel="noopener"`), so on a phone the store
  app takes over. Every click sends `store_link_clicked` (see Analytics).

## SEO files

| What | Where | Update when |
|---|---|---|
| Title, description, canonical, Open Graph, Twitter card | `pageMetadata()` in `lib/site.ts`, called by each page; home title/description are `HOME_TITLE` / `HOME_DESCRIPTION` (≤ 60 / ≤ 155 chars, tested) | copy changes |
| `robots.txt` | `app/robots.ts` (allow all, links the sitemap; the delete-account callback stays out of search with its own `noindex`) | rarely |
| `sitemap.xml` | `app/sitemap.ts` (`PAGES`) | add every new public page; bump `lastModified` when a page changes |
| JSON-LD (Organization, WebSite, MobileApplication, FAQPage) | `lib/jsonld.ts` | store URLs change (automatic via `lib/stores.ts`); add `aggregateRating` only with real ratings |
| Share image 1200×630 | `public/og-image.png`, source `scripts/og-image.html` | headline or screenshots change |
| Icons | `public/favicon.ico`, `favicon-32.png`, `icon.svg`, `apple-touch-icon.png` (180), `icon-192.png`, `icon-512.png`, `logo-96.png`, all from `assets/icon/icon_1024.png` | the app icon changes |
| Headers | `next.config.ts`: `Referrer-Policy: strict-origin-when-cross-origin` everywhere (so the store consoles see the site as referrer), `no-referrer` on `/delete-account*` (the callback URL carries a sign-in code); no framing anywhere | rarely |

Re-render the share image with Chrome (from `web-app/`):

```bash
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --hide-scrollbars \
  --force-device-scale-factor=1 --window-size=1200,630 --virtual-time-budget=3000 \
  --screenshot=public/og-image.png "file://$PWD/scripts/og-image.html"
```

Icons, e.g. `sips -z 180 180 ../assets/icon/icon_1024.png --out public/apple-touch-icon.png`.

### app-ads.txt (AdMob)

AdMob verifies the app by reading `app-ads.txt` at the root of the developer
website from the store listings. It lives in `public/app-ads.txt` and is
served as a static file at **https://perseveo.csmf.ro/app-ads.txt**
(`text/plain`, no middleware or rewrites touch it). The same line is also on
**https://www.csmf.ro/app-ads.txt** (csmf repo, `apps/web/public/app-ads.txt`),
so either developer website works. Current content, one line:

```
google.com, pub-5156448354942178, DIRECT, f08c47fec0942fa0
```

To update it: copy the exact line from AdMob (Apps → View all apps → app-ads.txt
→ "How to set up app-ads.txt"), edit the file (keep one entry per line and a
trailing newline; keep lines for other ad networks if any are added), check
`curl -i localhost:4317/app-ads.txt` after `pnpm build && pnpm start -p 4317`,
then merge to `main` (Vercel deploys). Update the csmf.ro copy the same way.
AdMob re-crawls on its own; "Check for updates" in the app-ads.txt tab speeds it up.

Analytics: PostHog EU, consent-gated, see [Analytics (PostHog)](#analytics-posthog).

Store URLs (App Store Connect → App Information / version page):

| Field | URL |
|---|---|
| Support URL | `https://perseveo.csmf.ro/support` (*live after the deploy task*) |
| Marketing URL | `https://perseveo.csmf.ro/` (*live after the deploy task*) |
| Privacy policy URL | `https://perseveo.csmf.ro/privacy` |
| Terms of Service (EULA note in the description, and Play listing) | `https://perseveo.csmf.ro/terms` (*live after merge*) |

Stack: Next.js 16 (App Router, TypeScript strict, ESLint), pnpm,
`@supabase/supabase-js`, Vitest + Testing Library. Styles come from
`confirm-pages/style.css` (palette, Fredoka/Nunito via `next/font`, the
rounded card, the fixed backdrop, light and dark).

## How deletion works

It does exactly what **Profile → Delete account** does in the app.

1. **Link.** `supabase.auth.signInWithOtp({ email, options: { shouldCreateUser: false, emailRedirectTo: <site>/delete-account/callback } })`
   with `flowType: "pkce"` (`lib/supabase.ts`). It never creates an account.
   The page **always** shows the same neutral message ("If an account exists
   for …, we sent a sign-in link"), whatever Supabase answers (unknown user,
   rate limit, …), so it doesn't reveal which emails have accounts. Only
   "couldn't reach the server" is shown, because that says nothing about
   the email.
2. **Callback.** The page exchanges `?code=` with
   `exchangeCodeForSession` (once, even under React StrictMode) and removes
   it from the address bar. It shows the signed-in email, the list of what
   gets deleted (the app's dialog and privacy section 8), and a field that
   must contain exactly `DELETE` (trimmed, case-sensitive, like the app)
   before the button is enabled.
3. **Delete.** `POST {SUPABASE_URL}/functions/v1/account-delete` with
   `apikey: <anon key>`, `Authorization: Bearer <access token>` and
   `{"confirm":"DELETE"}`, the same request as
   `lib/data/remote/http_account_api.dart` (contract: `supabase/API.md`).
   On 204 it signs out locally and shows "Your account is deleted".

Errors handled: expired link, used or invalid link, link opened in another
browser (PKCE needs the verifier stored by the browser that asked), network
errors (link request, code exchange and delete, all retryable), server
errors, an expired sign-in, and an account that is already deleted (a 401
from `account-delete`, then `auth.getUser` answers `user_not_found`). Every
error page offers a new link and the email fallback:
**vvsoftware2022@gmail.com**, from the account's address (people using
Apple's "Hide My Email" may not get the link).

The backend is unchanged. There is no server code here and no service-role
key: the browser only has the public anon key; `account-delete` uses its
own server-side key.

## Run locally

```bash
cd web-app
pnpm install
cp .env.example .env.local      # then fill in the two values
pnpm dev                        # http://localhost:3000
```

The values are the ones the Flutter app uses (`lib/core/config/env.dart`,
or `env/local.json` for a local Supabase). From the repo root, this writes
`.env.local` from `env.dart` without printing the key:

```bash
node -e "const fs=require('fs');const s=fs.readFileSync('lib/core/config/env.dart','utf8');const u=s.match(/_liveUrl = '([^']+)'/)[1];const k=s.match(/_liveAnonKey =\s*'([^']+)'/)[1];fs.writeFileSync('web-app/.env.local','NEXT_PUBLIC_SUPABASE_URL='+u+'\nNEXT_PUBLIC_SUPABASE_ANON_KEY='+k+'\n',{mode:0o600})"
```

Careful: with the live values, the link request **sends real email** from
the live project, and the callback can **really delete** an account. For
local testing use `supabase start` (Docker) and its URL/anon key: the
emails land in the local inbox (Mailpit, http://127.0.0.1:54324), and
`supabase/config.toml` allows `http://localhost:3000/delete-account/callback`.
Locally the `account-delete` function needs `supabase functions serve`.

A link only works on an allowed redirect URL. Anything else (for example
another port) falls back to `site_url`, the email-confirmed page.

### Environment

| Name | Value |
|---|---|
| `NEXT_PUBLIC_SUPABASE_URL` | `https://fwikodmrfoorbstmkedx.supabase.co` (or the local stack) |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | The public anon key (same as the app) |
| `NEXT_PUBLIC_POSTHOG_KEY` | PostHog project API key (`phc_…`, PostHog → Project settings). Optional: empty = no analytics, no banner |
| `NEXT_PUBLIC_POSTHOG_HOST` | Optional, defaults to `https://eu.i.posthog.com` |

All are inlined into the browser bundle at **build** time (rebuild after
changing them). Without them the pages still build and say "not
configured" with the email fallback. Only `.env.example` (names only) is
committed; `.env*.local` is ignored. **Never** put the service-role key in
this app.

## Analytics (PostHog)

PostHog Cloud EU via `posthog-js`, App Router pattern: the client provider
`components/AnalyticsProvider.tsx` wraps the root layout, starts PostHog
after mount and sends `$pageview` on every route change (client-side
navigations too). The posthog-js calls are all in `lib/posthog.ts`; consent,
config, URL cleaning and link classification in `lib/analytics.ts`.

**Without `NEXT_PUBLIC_POSTHOG_KEY` nothing loads**: no PostHog, no cookie
banner, no "Cookie settings" link.

Events (no personal data: no email, no ids, nothing typed):

| Event | Properties | When |
|---|---|---|
| `$pageview` | `$current_url` (callback URL without `?code=`/hash) | every route |
| `store_link_clicked` | `store`: `app_store`/`google_play`; `placement`: `hero`/`band`/`sticky_bar`/`footer`/`support`/`page` | click on an App Store / Google Play link |
| `support_email_clicked` | `topic`: `support`/`account_deletion`/`launch_notify`/`other`; `placement` | click on a mailto link |
| `delete_account_link_requested` | none | the delete-account link request was sent |
| `delete_account_confirmed` | none | the account was deleted on `/delete-account/callback` |

Off: session replay, autocapture, rage/dead clicks, heatmaps, exception
capture, web vitals, surveys, feature flags (no `/flags` call, no extra
scripts), person profiles (anonymous only). A `before_send` hook removes
the query and hash from every `/delete-account/callback` URL in any
property (the sign-in code).

Consent (most visitors are in the EU):

| State | What happens |
|---|---|
| No choice yet | Banner shown. PostHog runs with `persistence: "memory"`: no cookie, no localStorage; each page load is a new anonymous visitor. |
| Accept | `set_config({ persistence: "localStorage+cookie" })`: a host-only `ph_*` cookie (`cross_subdomain_cookie: false`, so never on other csmf.ro sites) and localStorage. |
| Decline | `opt_out_capturing()`, back to memory, PostHog's `ph_*` cookie/localStorage removed. Next visits don't load PostHog at all. We picked opt-out over "cookieless" because that's what a visitor expects from Decline. |

The choice is kept in localStorage (`perseveo.analytics-consent`);
**Cookie settings** in the footer reopens the banner. The privacy policy
describes it in its own section, "This website (perseveo.csmf.ro) and its
analytics" (`/privacy#website`).

Recommended in PostHog (project settings, by the owner): **Discard client
IP data** on, so only the derived country/city is kept.

### Set the key in Vercel

Vercel → the perseveo web project → Settings → Environment Variables:

1. `NEXT_PUBLIC_POSTHOG_KEY` = the project API key (PostHog → Project
   settings → Project API key, starts with `phc_`). Tick **Production** and
   **Preview** (leave Development off, or use a separate test project).
2. `NEXT_PUBLIC_POSTHOG_HOST` = `https://eu.i.posthog.com` (optional; same
   environments).
3. Redeploy (Deployments → … → Redeploy): `NEXT_PUBLIC_*` values are
   baked in at build time.

The project API key is public by design (it ends up in the browser
bundle), but keep it out of git anyway: `.env.example` has the names only.
Locally put it in `.env.local`, or leave it empty to work without analytics.

## Checks

```bash
pnpm typecheck   # next typegen && tsc --noEmit
pnpm lint
pnpm test        # Vitest: tests/*.test.ts(x), Supabase and fetch mocked
pnpm build
pnpm start -p 4317   # then curl /, /support, /privacy, /terms, /delete-account, /robots.txt, /sitemap.xml
```

## Deploy (Vercel)

A **new** Vercel project; don't touch the existing csmf.ro project.

| Setting | Value |
|---|---|
| Git repository | `firtacosmingmail/Perseveo` |
| Root Directory | `web-app` |
| Framework preset | Next.js |
| Install / build command | defaults (`pnpm install`, `next build`; pnpm is picked from `pnpm-lock.yaml` / `packageManager`) |
| Production branch | `main` |
| Environment variables (Production; Preview optional) | `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, `NEXT_PUBLIC_POSTHOG_KEY`, `NEXT_PUBLIC_POSTHOG_HOST` (see [Analytics](#analytics-posthog)) |
| Domain | `perseveo.csmf.ro` (if csmf.ro's DNS isn't on Vercel: CNAME `perseveo` → `cname.vercel-dns.com`) |

Optionally set "Ignored Build Step" to `git diff --quiet HEAD^ HEAD -- .` so
Flutter-only commits don't rebuild the site.

### Supabase: allow the callback URL

The link's `redirect_to` must be in the project's redirect allow list,
otherwise Supabase sends people to `site_url` instead. `uri_allow_list` is
**replaced as a whole**, so GET it first and keep every entry. On
2026-12-07 (read-only GET) it was:

```
https://firtacosmingmail.github.io/Perseveo/,https://firtacosmingmail.github.io/Perseveo/error.html,https://fwikodmrfoorbstmkedx.supabase.co/functions/v1/auth-confirm,habitquest://auth-callback
```

The PATCH body, [`docs/delete_account_allow_list_patch.json`](../docs/delete_account_allow_list_patch.json),
is that list plus the callback:

```json
{ "uri_allow_list": "https://firtacosmingmail.github.io/Perseveo/,https://firtacosmingmail.github.io/Perseveo/error.html,https://fwikodmrfoorbstmkedx.supabase.co/functions/v1/auth-confirm,habitquest://auth-callback,https://perseveo.csmf.ro/delete-account/callback" }
```

If the GET shows a different list, rebuild the body from it. Apply with the
Keychain token (README "Config push caveat"), never with
`supabase config push`:

```bash
curl -sS -X PATCH https://api.supabase.com/v1/projects/fwikodmrfoorbstmkedx/config/auth \
  -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" -H "Content-Type: application/json" \
  --data-binary @docs/delete_account_allow_list_patch.json -o /dev/null -w "%{http_code}\n"
```

Rollback: the same PATCH with the old list.

### The email

The live magic-link template (checked 2026-12-07) has subject "Your sign-in
link" and a generic body whose button is `{{ .ConfirmationURL }}`. That
works with PKCE as is: it goes through `/auth/v1/verify` and redirects to
`…/delete-account/callback?code=…`. It doesn't say "Perseveo", and the
sender is "Supabase Auth".

A branded version is ready but **optional**:
`supabase/templates/magic_link.html`, PATCH body
[`docs/magic_link_patch.json`](../docs/magic_link_patch.json)
(`mailer_subjects_magic_link` + `mailer_templates_magic_link_content`
only). On the free tier with Supabase's built-in email, template changes
have been rejected before (HTTP 400; see `docs/EMAIL_REBRAND.md`), so this
probably needs custom SMTP first.

Things to know:

- **Email rate limit.** The live project allows **2 auth emails per hour
  for the whole project** (`rate_limit_email_sent`, built-in email). Sign-up
  confirmations and these links share it. When it's used up the page still
  shows the neutral message (by design) but no email goes out; the fallback
  covers it. Custom SMTP raises the limit.
- **Unconfirmed accounts.** For an account that never confirmed its email,
  Supabase sends the *confirmation* email instead of the magic link. With the
  current stock confirmation template that link also lands on the callback
  and works. If the custom `auth-confirm` confirmation template
  (`docs/EMAIL_REBRAND.md`) is applied, those people land on the
  "email confirmed" page instead and must request a second link.

### After deploying, check

- `/`, `/support`, `/privacy`, `/delete-account`, `/robots.txt` and
  `/sitemap.xml` return 200 over HTTPS, with the right titles and the footer
  links. Check the share card (e.g. opengraph.xyz), the JSON-LD (Google Rich
  Results Test) and PageSpeed Insights (mobile LCP ≤ 2.5 s, CLS ≤ 0.1).
- End to end with a **throwaway** account only: sign up and confirm, ask for
  the link, open it in the same browser, type DELETE, then confirm the account
  can no longer sign in.
