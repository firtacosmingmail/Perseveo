# Store listing drafts

Drafts for the first Google Play (closed testing / alpha) and App Store
Connect (TestFlight) setup. Used by [`docs/RELEASE_CHECKLIST.md`](../RELEASE_CHECKLIST.md).
Developer name: **VV Software** (Romania). Contact email:
**vvsoftware2022@gmail.com**.

| File | Where it goes |
|---|---|
| [play-listing.md](play-listing.md) | Play Console → Main store listing, App access, alpha release notes |
| [app-store-listing.md](app-store-listing.md) | App Store Connect → version page, App Information, TestFlight "What to Test" |
| [play-data-safety.md](play-data-safety.md) | Play Console → App content → Data safety, Advertising ID, Ads |
| [app-store-privacy.md](app-store-privacy.md) | App Store Connect → App Privacy |
| [content-rating.md](content-rating.md) | Play IARC questionnaire, Target audience; App Store age rating |
| [export-compliance.md](export-compliance.md) | TestFlight export compliance / `ITSAppUsesNonExemptEncryption` |
| [screenshot-captions.md](screenshot-captions.md) | Caption proposals for the Release A screenshot set (both stores) |

**Release A** (local main d94aea2) is what these drafts describe: a planner
for finishing one goal (guided setup, block reminders with "Start focus",
focus timer, Today / Week / Goals, the "plans change" sheet, habits linked
to goals, Export my plan). No purchases and no AI; the free version shows
AdMob ads. Don't present a paid plan or AI as available; the only Pro
mention is the setup's "Coming with Pro" card (no price).

The privacy policy is [`confirm-pages/privacy.html`](../../confirm-pages/privacy.html),
served at <https://csmf.ro/perseveo/privacy> from the csmf.ro web app
(`apps/web/public/perseveo/privacy.html` in that repo, CSS inlined). That
URL still works.

**Web app (live since 2026-12-07):** [`web-app/`](../../web-app/README.md)
serves the same policy at **<https://perseveo.csmf.ro/privacy>** (section 10
adds the web deletion page; section 4 says what ads track and how to turn
it off; section 5 covers PostHog analytics; section 8 states the app
doesn't access the calendar), now the listing URL, and the deletion page
**<https://perseveo.csmf.ro/delete-account>**: the Play *Data safety →
Delete account URL*. Both answer 200 over HTTPS.
Keep these files in step with it when the app's data use changes (new SDK,
new synced field, analytics, etc.).
